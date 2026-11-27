import 'package:flutter_test/flutter_test.dart';
import 'package:aplikasi_gym/model/schedule.dart';

void main() {
  test('validation rejects empty fields and invalid numeric targets', () {
    ScheduleExercise parse({
      String name = 'Squat',
      String sets = '3',
      String reps = '10',
      String weight = '',
    }) => ScheduleExercise.parse(
      name: name,
      muscle: 'legs',
      equipment: 'barbell',
      sets: sets,
      reps: reps,
      weight: weight,
    );
    for (final values in [
      (name: '', sets: '3', reps: '10', weight: ''),
      (name: 'x', sets: '0', reps: '10', weight: ''),
      (name: 'x', sets: '1.5', reps: '10', weight: ''),
      (name: 'x', sets: '3', reps: '-1', weight: ''),
      (name: 'x', sets: '3', reps: '10', weight: '-1'),
      (name: 'x', sets: '3', reps: '10', weight: 'NaN'),
      (name: 'x', sets: '3', reps: '10', weight: 'Infinity'),
    ]) {
      expect(
        () => parse(
          name: values.name,
          sets: values.sets,
          reps: values.reps,
          weight: values.weight,
        ),
        throwsFormatException,
      );
    }
    expect(parse(weight: '0').weight, 0);
    expect(parse().weight, isNull);
    expect(
      () => WorkoutSchedule(
        id: 'x',
        name: '',
        weekdays: [1],
        exercises: [parse()],
      ),
      throwsFormatException,
    );
    expect(
      () => WorkoutSchedule(
        id: 'x',
        name: 'x',
        weekdays: [],
        exercises: [parse()],
      ),
      throwsFormatException,
    );
    expect(
      () => WorkoutSchedule(id: 'x', name: 'x', weekdays: [1], exercises: []),
      throwsFormatException,
    );
  });
  test('weekly schedule round trips snapshot and local weekdays', () {
    final e = ScheduleExercise.parse(
      name: 'Squat',
      muscle: 'legs',
      equipment: 'barbell',
      sets: '3',
      reps: '10',
      weight: '',
    );
    final s = WorkoutSchedule(
      id: 'stable',
      name: ' Legs ',
      weekdays: [1, 3],
      exercises: [e],
    );
    expect(s.toMap()['name'], 'Legs');
    expect(s.occursOn(DateTime(2026, 10, 19)), isTrue);
    expect(s.occursOn(DateTime(2026, 10, 20)), isFalse);
    final copy = WorkoutSchedule.fromMap(s.id, s.toMap());
    expect(copy.exercises.single.weight, isNull);
    expect(copy.exercises.single.equipment, 'barbell');
  });
}
