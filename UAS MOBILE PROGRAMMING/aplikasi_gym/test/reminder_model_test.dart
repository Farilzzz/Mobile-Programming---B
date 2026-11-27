import 'package:flutter_test/flutter_test.dart';
import 'package:aplikasi_gym/model/schedule.dart';

void main() {
  final data = <String, dynamic>{
    'name': 'Gym',
    'weekdays': [1],
    'exercises': [
      {'name': 'Row', 'sets': 3, 'reps': 10},
    ],
  };
  test('legacy remains untimed and reminder disabled', () {
    final s = WorkoutSchedule.fromMap('s', data);
    expect(s.toMap()['workoutMinutes'], isNull);
    expect(s.toMap()['reminderEnabled'], false);
    expect(s.toMap()['reminderMinutes'], 30);
  });
  test('reminder settings round trip and reject invalid boundaries', () {
    final timed = {
      ...data,
      'workoutMinutes': 0,
      'reminderMinutes': 60,
      'reminderEnabled': true,
    };
    final result = WorkoutSchedule.fromMap('s', timed).toMap();
    for (final key in [
      'workoutMinutes',
      'reminderMinutes',
      'reminderEnabled',
    ]) {
      expect(result[key], timed[key]);
    }
    for (final value in [-1, 1440]) {
      expect(
        () => WorkoutSchedule.fromMap('s', {...timed, 'workoutMinutes': value}),
        throwsFormatException,
      );
    }
    expect(
      () => WorkoutSchedule.fromMap('s', {...timed, 'reminderMinutes': 5}),
      throwsFormatException,
    );
    expect(
      () => WorkoutSchedule.fromMap('s', {...timed, 'workoutMinutes': null}),
      throwsFormatException,
    );
  });
}
