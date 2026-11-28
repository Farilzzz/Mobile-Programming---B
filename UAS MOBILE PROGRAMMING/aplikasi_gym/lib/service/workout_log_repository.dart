import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:sqflite/sqflite.dart';
import 'local_database.dart';

abstract class WorkoutLogRepository {
  String newId();
  Stream<List<Map<String, dynamic>>> watchLogs();
  Future<void> addSingleLog(Map<String, dynamic> data);
  Future<void> updateSingleLog(String logId, Map<String, dynamic> data);
  Future<void> saveSession(String sessionId, Map<String, dynamic> data);
  Future<void> deleteLog(String logId);
  Future<Map<String, dynamic>?> getActiveSession();
  Future<void> saveDraft(String sessionId, Map<String, dynamic> data);
}

bool _isTerminal(Map<String, dynamic>? data) =>
    data != null &&
    data['type'] == 'session' &&
    (data['status'] == null ||
        const ['completed', 'cancelled', 'missed'].contains(data['status']));

Map<String, dynamic> _draftData(Map<String, dynamic> data) => {
  ...data,
  'type': 'session',
  'status': 'paused',
};

class LocalWorkoutLogRepository implements WorkoutLogRepository {
  final Future<Database> Function()? _dbProvider;
  final Map<String, Set<StreamController<List<Map<String, dynamic>>>>>
  _listeners = {};

  LocalWorkoutLogRepository({Future<Database> Function()? dbProvider})
    : _dbProvider = dbProvider;

  Future<Database> _getDb() async {
    if (_dbProvider != null) return await _dbProvider();
    return await LocalDatabase.instance.database;
  }

  @override
  String newId() {
    final rand = Random().nextInt(9999).toString().padLeft(4, '0');
    return 'log_${DateTime.now().millisecondsSinceEpoch}_$rand';
  }

  Map<String, dynamic> _rowToMap(Map<String, dynamic> row) {
    final map = Map<String, dynamic>.from(row);
    if (map['exercises'] is String) {
      try {
        map['exercises'] = jsonDecode(map['exercises'] as String);
      } catch (_) {
        map['exercises'] = [];
      }
    }
    if (map['metadata'] is String) {
      try {
        map['metadata'] = jsonDecode(map['metadata'] as String);
      } catch (_) {
        map['metadata'] = {};
      }
    }
    return map;
  }

  Future<List<Map<String, dynamic>>> _loadList() async {
    final db = await _getDb();
    final rows = await db.query('workout_logs', orderBy: 'created_at DESC');
    final logs = rows.map(_rowToMap).toList();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    // Derive due days from real saved schedules, never invent exercises.
    final schedules = await db.query('schedules');
    for (final schedule in schedules) {
      final created = DateTime.tryParse(
        schedule['created_at'] as String? ?? '',
      );
      if (created == null) continue;
      final days = (jsonDecode(schedule['weekdays'] as String) as List)
          .cast<int>();
      for (
        var day = DateTime(created.year, created.month, created.day);
        !day.isAfter(today);
        day = DateTime(day.year, day.month, day.day + 1)
      ) {
        if (!days.contains(day.weekday)) continue;
        final due = DateTime(day.year, day.month, day.day, 7);
        await db.insert('schedule_occurrences', {
          'schedule_id': schedule['id'],
          'name': schedule['name'],
          'due_at': due.toIso8601String(),
          'status': 'scheduled',
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
    }
    for (final occurrence in await db.query('schedule_occurrences')) {
      final due = DateTime.parse(occurrence['due_at'] as String);
      final matched = logs.any((log) {
        if (log['schedule_id'] != occurrence['schedule_id']) return false;
        final date = DateTime.tryParse(
          (log['start_time'] ?? log['created_at']).toString(),
        );
        return date != null &&
            date.year == due.year &&
            date.month == due.month &&
            date.day == due.day;
      });
      if (matched) continue;
      final status = occurrence['status'] == 'cancelled'
          ? 'cancelled'
          : DateTime(due.year, due.month, due.day).isBefore(today)
          ? 'missed'
          : 'scheduled';
      logs.add({
        'id': 'occurrence_${occurrence['id']}',
        'type': 'session',
        'schedule_id': occurrence['schedule_id'],
        'schedule_name': occurrence['name'],
        'status': status,
        'created_at': occurrence['due_at'],
      });
    }
    logs.sort(
      (a, b) =>
          b['created_at'].toString().compareTo(a['created_at'].toString()),
    );
    return logs;
  }

  void _notify() async {
    final listeners = _listeners['all'];
    if (listeners == null || listeners.isEmpty) return;
    try {
      final items = await _loadList();
      for (final ctrl in Set.of(listeners)) {
        if (!ctrl.isClosed) ctrl.add(items);
      }
    } catch (e) {
      for (final ctrl in Set.of(listeners)) {
        if (!ctrl.isClosed) ctrl.addError(e);
      }
    }
  }

  @override
  Stream<List<Map<String, dynamic>>> watchLogs() {
    late StreamController<List<Map<String, dynamic>>> ctrl;
    ctrl = StreamController<List<Map<String, dynamic>>>.broadcast(
      onListen: () async {
        _listeners.putIfAbsent('all', () => {}).add(ctrl);
        try {
          final items = await _loadList();
          if (!ctrl.isClosed) ctrl.add(items);
        } catch (e) {
          if (!ctrl.isClosed) ctrl.addError(e);
        }
      },
      onCancel: () {
        _listeners['all']?.remove(ctrl);
      },
    );
    return ctrl.stream;
  }

  @override
  Future<void> addSingleLog(Map<String, dynamic> data) async {
    final db = await _getDb();
    final id = newId();
    final row = <String, dynamic>{
      'id': id,
      'owner': '',
      'type': data['type'] ?? 'manual',
      'exercise_name': data['exercise_name'],
      'sets': data['sets'],
      'reps': data['reps'],
      'weight_kg': data['weight_kg'],
      'created_at': DateTime.now().toIso8601String(),
    };
    await db.insert('workout_logs', row);
    _notify();
  }

  @override
  Future<void> updateSingleLog(String logId, Map<String, dynamic> data) async {
    final db = await _getDb();
    final updateFields = <String, dynamic>{};
    if (data.containsKey('exercise_name'))
      updateFields['exercise_name'] = data['exercise_name'];
    if (data.containsKey('sets')) updateFields['sets'] = data['sets'];
    if (data.containsKey('reps')) updateFields['reps'] = data['reps'];
    if (data.containsKey('weight_kg'))
      updateFields['weight_kg'] = data['weight_kg'];

    if (updateFields.isNotEmpty) {
      await db.update(
        'workout_logs',
        updateFields,
        where: 'id = ?',
        whereArgs: [logId],
      );
      _notify();
    }
  }

  @override
  Future<void> saveSession(String sessionId, Map<String, dynamic> data) async {
    final db = await _getDb();

    // Check terminal condition
    final existing = await db.query(
      'workout_logs',
      where: 'id = ?',
      whereArgs: [sessionId],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      final currentMap = _rowToMap(existing.first);
      if (_isTerminal(currentMap) && data['status'] != 'completed') {
        return; // Terminal protection: completed session cannot be downgraded
      }
    }

    String formatDate(dynamic d) {
      if (d is DateTime) return d.toIso8601String();
      if (d is String) return d;
      return DateTime.now().toIso8601String();
    }

    final row = <String, dynamic>{
      'id': sessionId,
      'owner': '',
      'type': 'session',
      'status': data['status'] ?? 'completed',
      'schedule_id': data['schedule_id'],
      'schedule_name': data['schedule_name'],
      'start_time': data['start_time'] != null
          ? formatDate(data['start_time'])
          : null,
      'end_time': data['end_time'] != null
          ? formatDate(data['end_time'])
          : null,
      'completed_at': data['completed_at'] != null
          ? formatDate(data['completed_at'])
          : null,
      'created_at': data['created_at'] != null
          ? formatDate(data['created_at'])
          : DateTime.now().toIso8601String(),
      'accumulated_seconds': data['accumulated_seconds'] ?? 0,
      'duration_seconds': data['duration_seconds'] ?? 0,
      'exercises': data['exercises'] != null
          ? jsonEncode(data['exercises'])
          : '[]',
      'metadata': data['metadata'] != null
          ? jsonEncode(data['metadata'])
          : '{}',
    };

    await db.insert(
      'workout_logs',
      row,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    _notify();
  }

  @override
  Future<void> saveDraft(String sessionId, Map<String, dynamic> data) =>
      saveSession(sessionId, _draftData(data));

  @override
  Future<Map<String, dynamic>?> getActiveSession() async {
    final db = await _getDb();
    final rows = await db.query(
      'workout_logs',
      where: 'type = ? AND (status = ? OR status = ?)',
      whereArgs: ['session', 'paused', 'in_progress'],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _rowToMap(rows.first);
  }

  @override
  Future<void> deleteLog(String logId) async {
    final db = await _getDb();
    if (logId.startsWith('occurrence_')) {
      await db.delete(
        'schedule_occurrences',
        where: 'id = ?',
        whereArgs: [int.parse(logId.substring(11))],
      );
    } else {
      await db.delete('workout_logs', where: 'id = ?', whereArgs: [logId]);
    }
    _notify();
  }
}

class InMemoryWorkoutLogRepository implements WorkoutLogRepository {
  final Map<String, Map<String, Map<String, dynamic>>> _storage = {};
  final Map<String, Set<StreamController<List<Map<String, dynamic>>>>>
  _listeners = {};
  int _idCounter = 0;

  List<Map<String, dynamic>> _currentList() {
    final list = _storage['all']?.values.toList() ?? [];
    list.sort((a, b) {
      final da =
          DateTime.tryParse(a['created_at']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0);
      final db =
          DateTime.tryParse(b['created_at']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0);
      return db.compareTo(da);
    });
    return List.unmodifiable(list);
  }

  void _emit() {
    final current = _currentList();
    final active = _listeners['all'];
    if (active != null) {
      for (final ctrl in Set.of(active)) {
        if (!ctrl.isClosed) ctrl.add(current);
      }
    }
  }

  @override
  String newId() => 'log_${++_idCounter}';

  @override
  Stream<List<Map<String, dynamic>>> watchLogs() {
    late StreamController<List<Map<String, dynamic>>> ctrl;
    ctrl = StreamController<List<Map<String, dynamic>>>.broadcast(
      onListen: () {
        _listeners.putIfAbsent('all', () => {}).add(ctrl);
        ctrl.add(_currentList());
      },
      onCancel: () {
        _listeners['all']?.remove(ctrl);
      },
    );
    return ctrl.stream;
  }

  @override
  Future<void> addSingleLog(Map<String, dynamic> data) async {
    final records = _storage.putIfAbsent('all', () => {});
    final id = newId();
    records[id] = {
      'id': id,
      ...data,
      'created_at': DateTime.now().toIso8601String(),
    };
    _emit();
  }

  @override
  Future<void> updateSingleLog(String logId, Map<String, dynamic> data) async {
    final records = _storage['all'];
    if (records != null && records.containsKey(logId)) {
      records[logId] = {...records[logId]!, ...data};
      _emit();
    }
  }

  @override
  Future<void> saveSession(String sessionId, Map<String, dynamic> data) async {
    final records = _storage.putIfAbsent('all', () => {});
    final current = records[sessionId];
    if (_isTerminal(current) && data['status'] != 'completed') {
      return;
    }
    records[sessionId] = {
      'id': sessionId,
      ...data,
      'created_at':
          data['created_at']?.toString() ?? DateTime.now().toIso8601String(),
    };
    _emit();
  }

  @override
  Future<void> saveDraft(String sessionId, Map<String, dynamic> data) =>
      saveSession(sessionId, _draftData(data));

  @override
  Future<Map<String, dynamic>?> getActiveSession() async {
    final records = _storage['all'];
    if (records == null) return null;
    for (final doc in records.values) {
      if (doc['type'] == 'session' &&
          (doc['status'] == 'paused' || doc['status'] == 'in_progress')) {
        return doc;
      }
    }
    return null;
  }

  @override
  Future<void> deleteLog(String logId) async {
    _storage['all']?.remove(logId);
    _emit();
  }
}
