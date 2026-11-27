import 'exercise_model.dart';

class ScheduleExercise {
  final String exerciseId;
  final Map<String, dynamic>? snapshot;
  ExerciseModel get exercise => ExerciseModel.fromJson(
    snapshot ??
        {
          'name': name,
          'muscle': muscle,
          'equipment': equipment,
          'exerciseId': exerciseId,
        },
  );
  final String name, muscle, equipment;
  final int sets, reps;
  final double? weight;

  const ScheduleExercise({
    required this.name,
    required this.muscle,
    required this.equipment,
    required this.sets,
    required this.reps,
    this.weight,
    this.exerciseId = '',
    this.snapshot,
  });

  static int _positive(String value, String label) {
    final n = int.tryParse(value.trim());
    if (n == null || n <= 0) {
      throw FormatException('$label harus bilangan bulat positif');
    }
    return n;
  }

  factory ScheduleExercise.parse({
    required String name,
    required String muscle,
    required String equipment,
    required String sets,
    required String reps,
    required String weight,
    String exerciseId = '',
    Map<String, dynamic>? snapshot,
  }) {
    if (name.trim().isEmpty) {
      throw const FormatException('Nama latihan wajib diisi');
    }
    final load = weight.trim().isEmpty ? null : double.tryParse(weight.trim());
    if (weight.trim().isNotEmpty &&
        (load == null || !load.isFinite || load < 0)) {
      throw const FormatException('Berat harus angka >= 0');
    }
    return ScheduleExercise(
      name: name.trim(),
      muscle: muscle.trim(),
      equipment: equipment.trim(),
      sets: _positive(sets, 'Sets'),
      reps: _positive(reps, 'Reps'),
      weight: load,
      exerciseId: exerciseId,
      snapshot: snapshot,
    );
  }

  Map<String, dynamic> toMap() => {
    'exerciseId': exerciseId,
    'snapshot': snapshot,
    'name': name,
    'muscle': muscle,
    'equipment': equipment,
    'sets': sets,
    'reps': reps,
    'weight': weight,
  };
  factory ScheduleExercise.fromMap(Map<String, dynamic> data) =>
      ScheduleExercise.parse(
        exerciseId: data['exerciseId'] as String? ?? '',
        snapshot: data['snapshot'] is Map
            ? Map<String, dynamic>.from(data['snapshot'])
            : null,
        name: data['name'] as String? ?? '',
        muscle: data['muscle'] as String? ?? '',
        equipment: data['equipment'] as String? ?? '',
        sets: '${data['sets']}',
        reps: '${data['reps']}',
        weight: data['weight'] == null ? '' : '${data['weight']}',
      );
}

class WorkoutSchedule {
  final String id, name;
  final List<int> weekdays;
  final List<ScheduleExercise> exercises;
  final int? workoutMinutes;
  final int reminderMinutes;
  final bool reminderEnabled;

  WorkoutSchedule({
    required this.id,
    required String name,
    required List<int> weekdays,
    required List<ScheduleExercise> exercises,
    this.workoutMinutes,
    this.reminderMinutes = 30,
    this.reminderEnabled = false,
  }) : name = name.trim(),
       weekdays = List.unmodifiable(weekdays),
       exercises = List.unmodifiable(exercises) {
    if (workoutMinutes != null &&
        (workoutMinutes! < 0 || workoutMinutes! >= 1440)) {
      throw const FormatException('Jam latihan tidak valid');
    }
    if (![0, 15, 30, 60].contains(reminderMinutes)) {
      throw const FormatException('Pengingat harus 0, 15, 30, atau 60 menit');
    }
    if (reminderEnabled && workoutMinutes == null) {
      throw const FormatException('Pilih jam latihan untuk pengingat');
    }
    if (this.name.isEmpty) {
      throw const FormatException('Nama jadwal wajib diisi');
    }
    if (weekdays.isEmpty ||
        weekdays.any((d) => d < 1 || d > 7) ||
        weekdays.toSet().length != weekdays.length) {
      throw const FormatException('Pilih minimal satu hari (Senin–Minggu)');
    }
    if (exercises.isEmpty) {
      throw const FormatException('Pilih minimal satu latihan');
    }
  }

  bool occursOn(DateTime localDate) => weekdays.contains(localDate.weekday);
  Map<String, dynamic> toMap() => {
    'name': name,
    'weekdays': weekdays,
    'workoutMinutes': workoutMinutes,
    'reminderMinutes': reminderMinutes,
    'reminderEnabled': reminderEnabled,
    'exercises': exercises.map((e) => e.toMap()).toList(),
  };
  factory WorkoutSchedule.fromMap(String id, Map<String, dynamic> data) =>
      WorkoutSchedule(
        id: id,
        workoutMinutes: data['workoutMinutes'] as int?,
        reminderMinutes: data['reminderMinutes'] as int? ?? 30,
        reminderEnabled: data['reminderEnabled'] as bool? ?? false,
        name: data['name'] as String? ?? '',
        weekdays: (data['weekdays'] as List)
            .map((e) => (e as num).toInt())
            .toList(),
        exercises: (data['exercises'] as List)
            .map(
              (e) =>
                  ScheduleExercise.fromMap(Map<String, dynamic>.from(e as Map)),
            )
            .toList(),
      );
}
