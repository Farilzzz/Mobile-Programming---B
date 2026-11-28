class WorkoutLogInput {
  final String exerciseName;
  final int sets;
  final int reps;
  final double weightKg;

  const WorkoutLogInput({
    required this.exerciseName,
    required this.sets,
    required this.reps,
    required this.weightKg,
  });

  factory WorkoutLogInput.parse({
    required String exerciseName,
    required String setsText,
    required String repsText,
    required String weightText,
  }) {
    final cleanName = exerciseName.trim();
    if (cleanName.isEmpty) {
      throw const FormatException('Nama latihan tidak boleh kosong.');
    }

    final trimmedSets = setsText.trim();
    final parsedSets = int.tryParse(trimmedSets);
    if (parsedSets == null || parsedSets <= 0) {
      throw const FormatException(
        'Jumlah set harus berupa angka bulat positif (> 0).',
      );
    }

    final trimmedReps = repsText.trim();
    final parsedReps = int.tryParse(trimmedReps);
    if (parsedReps == null || parsedReps <= 0) {
      throw const FormatException(
        'Jumlah repetisi harus berupa angka bulat positif (> 0).',
      );
    }

    final trimmedWeight = weightText.trim();
    final parsedWeight = double.tryParse(trimmedWeight);
    if (parsedWeight == null ||
        parsedWeight < 0 ||
        parsedWeight.isNaN ||
        parsedWeight.isInfinite) {
      throw const FormatException(
        'Beban (kg) harus berupa angka valid (>= 0 kg).',
      );
    }

    return WorkoutLogInput(
      exerciseName: cleanName,
      sets: parsedSets,
      reps: parsedReps,
      weightKg: parsedWeight,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'exercise_name': exerciseName,
      'sets': sets,
      'reps': reps,
      'weight_kg': weightKg,
    };
  }
}
