class DraftExercise {
  final String name;
  final bool completed;
  final String setsRaw;
  final String repsRaw;
  final String weightRaw;
  final String notes;
  final int targetSets;
  final int targetReps;
  final double? targetWeight;
  final String muscle;
  final String equipment;

  const DraftExercise({
    required this.name,
    required this.completed,
    required this.setsRaw,
    required this.repsRaw,
    required this.weightRaw,
    this.notes = '',
    required this.targetSets,
    required this.targetReps,
    this.targetWeight,
    this.muscle = '',
    this.equipment = '',
  });

  Map<String, dynamic> toMap() => {
    'exercise_name': name,
    'completed': completed,
    'sets_raw': setsRaw,
    'reps_raw': repsRaw,
    'weight_raw': weightRaw,
    'notes': notes,
    'target_sets': targetSets,
    'target_reps': targetReps,
    'target_weight': targetWeight,
    'muscle': muscle,
    'equipment': equipment,
  };

  factory DraftExercise.fromMap(Map<String, dynamic> m) => DraftExercise(
    name: m['exercise_name']?.toString() ?? '',
    completed: m['completed'] == true,
    setsRaw: m['sets_raw']?.toString() ?? (m['actual_sets']?.toString() ?? ''),
    repsRaw: m['reps_raw']?.toString() ?? (m['actual_reps']?.toString() ?? ''),
    weightRaw:
        m['weight_raw']?.toString() ?? (m['actual_weight']?.toString() ?? ''),
    notes: m['notes']?.toString() ?? '',
    targetSets: (m['target_sets'] as num?)?.toInt() ?? 0,
    targetReps: (m['target_reps'] as num?)?.toInt() ?? 0,
    targetWeight: (m['target_weight'] as num?)?.toDouble(),
    muscle: m['muscle']?.toString() ?? '',
    equipment: m['equipment']?.toString() ?? '',
  );
}

class WorkoutSessionDraft {
  final String sessionId;
  final String? scheduleId;
  final String scheduleName;
  final DateTime startTime;
  final int accumulatedSeconds;
  final DateTime? pausedAt;
  final String status;
  final Map<String, dynamic> metadata;
  final List<DraftExercise> exercises;

  const WorkoutSessionDraft({
    required this.sessionId,
    this.scheduleId,
    required this.scheduleName,
    required this.startTime,
    required this.accumulatedSeconds,
    this.pausedAt,
    this.status = 'paused',
    this.metadata = const {},
    required this.exercises,
  });

  Map<String, dynamic> toMap() => {
    'type': 'session',
    'status': status,
    'schedule_id': scheduleId,
    'schedule_name': scheduleName,
    'start_time': startTime.toIso8601String(),
    'created_at': startTime.toIso8601String(),
    'accumulated_seconds': accumulatedSeconds,
    'paused_at': pausedAt?.toIso8601String(),
    'metadata': metadata,
    'exercises': exercises.map((e) => e.toMap()).toList(),
    'updated_at': DateTime.now().toIso8601String(),
  };

  factory WorkoutSessionDraft.fromMap(String id, Map<String, dynamic> m) {
    return WorkoutSessionDraft(
      sessionId: id,
      scheduleId: m['schedule_id']?.toString(),
      scheduleName: m['schedule_name']?.toString() ?? 'Workout',
      startTime: _parseDateTime(m['start_time']),
      accumulatedSeconds: (m['accumulated_seconds'] as num?)?.toInt() ?? 0,
      pausedAt: m['paused_at'] != null ? _parseDateTime(m['paused_at']) : null,
      status: m['status']?.toString() ?? 'paused',
      metadata: m['metadata'] is Map
          ? Map<String, dynamic>.from(m['metadata'] as Map)
          : {},
      exercises: (m['exercises'] as List? ?? [])
          .map(
            (e) => DraftExercise.fromMap(Map<String, dynamic>.from(e as Map)),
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
