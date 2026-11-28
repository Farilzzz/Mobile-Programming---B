String formatWorkoutDuration(Duration duration) {
  final seconds = duration.inSeconds < 0 ? 0 : duration.inSeconds;
  return '${seconds ~/ 60} min ${(seconds % 60).toString().padLeft(2, '0')} sec';
}

class SessionExercise {
  final String name, notes, muscle, equipment;
  final int targetSets, targetReps, actualSets, actualReps;
  final double? targetWeight, actualWeight;

  const SessionExercise({
    required this.name,
    required this.targetSets,
    required this.targetReps,
    this.targetWeight,
    required this.actualSets,
    required this.actualReps,
    this.actualWeight,
    this.notes = '',
    this.muscle = '',
    this.equipment = '',
  });

  factory SessionExercise.parse({
    required String name,
    required int targetSets,
    required int targetReps,
    double? targetWeight,
    required String sets,
    required String reps,
    required String weight,
    String notes = '',
    String muscle = '',
    String equipment = '',
  }) {
    final s = int.tryParse(sets.trim());
    final r = int.tryParse(reps.trim());
    final w = weight.trim().isEmpty ? null : double.tryParse(weight.trim());

    if (name.trim().isEmpty) {
      throw const FormatException('Nama latihan wajib diisi');
    }
    if (s == null || s <= 0) {
      throw const FormatException('Sets harus bilangan bulat > 0');
    }
    if (r == null || r <= 0) {
      throw const FormatException('Reps harus bilangan bulat > 0');
    }
    if (weight.trim().isNotEmpty && (w == null || !w.isFinite || w < 0)) {
      throw const FormatException('Weight harus angka >= 0');
    }

    return SessionExercise(
      name: name.trim(),
      targetSets: targetSets,
      targetReps: targetReps,
      targetWeight: targetWeight,
      actualSets: s,
      actualReps: r,
      actualWeight: w,
      notes: notes.trim(),
      muscle: muscle.trim(),
      equipment: equipment.trim(),
    );
  }

  Map<String, dynamic> toMap() => {
    'exercise_name': name,
    'target_sets': targetSets,
    'target_reps': targetReps,
    'target_weight': targetWeight,
    'actual_sets': actualSets,
    'actual_reps': actualReps,
    'actual_weight': actualWeight,
    'notes': notes,
    if (muscle.isNotEmpty) 'muscle': muscle,
    if (equipment.isNotEmpty) 'equipment': equipment,
  };

  factory SessionExercise.fromMap(Map<String, dynamic> m) => SessionExercise(
    name: m['exercise_name']?.toString() ?? '',
    targetSets: (m['target_sets'] as num?)?.toInt() ?? 0,
    targetReps: (m['target_reps'] as num?)?.toInt() ?? 0,
    targetWeight: (m['target_weight'] as num?)?.toDouble(),
    actualSets: (m['actual_sets'] as num?)?.toInt() ?? 0,
    actualReps: (m['actual_reps'] as num?)?.toInt() ?? 0,
    actualWeight: (m['actual_weight'] as num?)?.toDouble(),
    notes: m['notes']?.toString() ?? '',
    muscle: m['muscle']?.toString() ?? '',
    equipment: m['equipment']?.toString() ?? '',
  );
}

class WorkoutSession {
  final String id, name;
  final String? scheduleId;
  final String status;
  final DateTime start, end;
  final List<SessionExercise> exercises;

  WorkoutSession({
    required this.id,
    required this.name,
    this.scheduleId,
    this.status = 'completed',
    required this.start,
    required this.end,
    required List<SessionExercise> exercises,
  }) : exercises = List.unmodifiable(exercises) {
    if (name.trim().isEmpty || exercises.isEmpty || end.isBefore(start)) {
      throw const FormatException('Sesi tidak valid');
    }
  }

  Duration get duration => end.difference(start);
  int get totalSets => exercises.fold(0, (acc, e) => acc + e.actualSets);
  int get totalReps =>
      exercises.fold(0, (acc, e) => acc + e.actualSets * e.actualReps);

  Map<String, dynamic> toMap() => {
    'type': 'session',
    'status': status,
    'schedule_id': scheduleId,
    'schedule_name': name,
    'start_time': start.toIso8601String(),
    'end_time': end.toIso8601String(),
    'completed_at': end.toIso8601String(),
    'created_at': end.toIso8601String(),
    'exercises': exercises.map((e) => e.toMap()).toList(),
  };

  factory WorkoutSession.fromMap(String id, Map<String, dynamic> m) {
    final startTime = _parseDateTime(m['start_time']);
    final endTime = _parseDateTime(m['end_time'] ?? m['completed_at']);
    return WorkoutSession(
      id: id,
      name: m['schedule_name']?.toString() ?? 'Workout',
      scheduleId: m['schedule_id']?.toString(),
      status: m['status']?.toString() ?? 'completed',
      start: startTime,
      end: endTime,
      exercises: (m['exercises'] as List? ?? [])
          .map(
            (e) => SessionExercise.fromMap(Map<String, dynamic>.from(e as Map)),
          )
          .toList(),
    );
  }

  static DateTime _parseDateTime(dynamic val) {
    if (val is DateTime) return val;
    if (val is String) {
      final parsed = DateTime.tryParse(val);
      if (parsed != null) return parsed;
    }
    if (val is int) {
      return DateTime.fromMillisecondsSinceEpoch(val);
    }
    return DateTime.now();
  }
}

class WorkoutProgress {
  final int completedSessions, sessionsThisWeek, loggedExercises;

  const WorkoutProgress(
    this.completedSessions,
    this.sessionsThisWeek,
    this.loggedExercises,
  );

  static WorkoutProgress calculate(
    List<Map<String, dynamic>> logs,
    DateTime now,
  ) {
    var completed = 0;
    var thisWeek = 0;
    var exercisesCount = 0;

    final startOfWeek = DateTime(
      now.year,
      now.month,
      now.day - (now.weekday - 1),
    );

    for (final log in logs) {
      final type = log['type']?.toString();
      if (type == 'session') {
        final status = log['status']?.toString();
        if (status == null || status == 'completed') {
          completed++;
          final dt = WorkoutSession._parseDateTime(
            log['completed_at'] ?? log['created_at'],
          );
          if (!dt.isBefore(startOfWeek) && !dt.isAfter(now)) {
            thisWeek++;
          }
          final exList = log['exercises'] as List? ?? [];
          exercisesCount += exList.length;
        }
      } else {
        // Manual log
        exercisesCount++;
      }
    }

    return WorkoutProgress(completed, thisWeek, exercisesCount);
  }
}
