import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import '../model/exercise_model.dart';
import 'api_service.dart';
import 'local_database.dart';

class CatalogStore extends ChangeNotifier {
  CatalogStore._();
  static final instance = CatalogStore._();
  final _api = ApiService();
  final Map<String, ExerciseModel> items = {};
  final Map<String, ExerciseModel> favorites = {};
  final Set<String> _cursors = {};
  Future<void>? _initializing;
  String? _cursor;
  bool complete = false, syncing = false;
  int total = 0;
  String error = '';

  Future<void> initialize() => _initializing ??= _load();
  Future<void> _load() async {
    try {
      final db = await LocalDatabase.instance.database;
      for (final row in await db.query('exercise_catalog')) {
        final e = ExerciseModel.fromJson(jsonDecode(row['snapshot'] as String));
        items[e.exerciseId] = e;
      }
      for (final row in await db.query('favorites')) {
        final e = ExerciseModel.fromJson(jsonDecode(row['snapshot'] as String));
        favorites[e.exerciseId] = e;
      }
      final state = await db.query('catalog_state', where: 'id = 1');
      if (state.isNotEmpty) {
        _cursor = state.first['cursor'] as String?;
        complete = state.first['complete'] == 1;
        total = state.first['total'] as int;
        _cursors.addAll(
          (jsonDecode(state.first['cursors'] as String) as List).cast<String>(),
        );
      }
      notifyListeners();
    } catch (e) {
      error = 'Cache lokal gagal dimuat: $e';
      _initializing = null;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> sync() async {
    if (syncing) return;
    syncing = true;
    error = '';
    notifyListeners();
    try {
      await initialize();
      while (!complete) {
        ExerciseApiResponse? page;
        for (var attempt = 0; attempt < 3; attempt++) {
          try {
            page = await _api.fetchExercisesPage(limit: 25, cursor: _cursor);
            break;
          } on ExerciseApiException catch (e) {
            if (attempt == 2 ||
                (e.statusCode != null &&
                    e.statusCode != 429 &&
                    e.statusCode! < 500))
              rethrow;
            await Future<void>.delayed(
              Duration(
                seconds: e.statusCode == 429
                    ? 15 * (attempt + 1)
                    : 2 * (attempt + 1),
              ),
            );
          }
        }
        final p = page!;
        // Only the server's explicit terminal metadata marks a complete catalog.
        if (p.exercises.any((e) => e.exerciseId.isEmpty)) {
          throw const ExerciseApiException(
            'Respons berisi latihan tanpa ID. Sinkronisasi dihentikan.',
          );
        }
        final next = p.nextCursor;
        final stalled =
            p.hasNextPage &&
            (next == null ||
                next.isEmpty ||
                next == _cursor ||
                _cursors.contains(next) ||
                p.exercises.isEmpty);
        final db = await LocalDatabase.instance.database;
        final seen = {..._cursors, if (_cursor != null) _cursor!};
        await db.transaction((txn) async {
          for (final e in p.exercises) {
            await txn.insert('exercise_catalog', {
              'id': e.exerciseId,
              'snapshot': jsonEncode(e.toMap()),
            }, conflictAlgorithm: ConflictAlgorithm.replace);
          }
          await txn.insert('catalog_state', {
            'id': 1,
            'cursor': stalled ? _cursor : next,
            'complete': !p.hasNextPage ? 1 : 0,
            'total': p.total,
            'cursors': jsonEncode(seen.toList()),
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        });
        for (final e in p.exercises) {
          items[e.exerciseId] = e;
        }
        total = p.total;
        complete = !p.hasNextPage;
        if (!stalled) {
          _cursor = next;
          _cursors.addAll(seen);
        }
        notifyListeners();
        if (stalled)
          throw const ExerciseApiException(
            'Cursor pagination berulang/tidak valid. Data parsial disimpan; coba Retry.',
          );
        if (!complete)
          await Future<void>.delayed(const Duration(milliseconds: 450));
      }
    } catch (e) {
      error =
          'Sinkronisasi terhenti. Data yang sudah dimuat tetap tersedia. $e';
    } finally {
      syncing = false;
      notifyListeners();
    }
  }

  Future<void> toggleFavorite(ExerciseModel e) async {
    if (e.exerciseId.isEmpty)
      throw StateError('Latihan lama ini tidak memiliki ID API.');
    await initialize();
    final db = await LocalDatabase.instance.database;
    if (favorites.containsKey(e.exerciseId)) {
      await db.delete('favorites', where: 'id = ?', whereArgs: [e.exerciseId]);
      favorites.remove(e.exerciseId);
    } else {
      await db.insert('favorites', {
        'id': e.exerciseId,
        'snapshot': jsonEncode(e.toMap()),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      favorites[e.exerciseId] = e;
    }
    notifyListeners();
  }
}
