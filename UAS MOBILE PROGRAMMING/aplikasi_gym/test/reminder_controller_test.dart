import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:aplikasi_gym/service/notification_service.dart';
import 'package:aplikasi_gym/controller/schedule_controller.dart';
import 'package:aplikasi_gym/service/schedule_repository.dart';
import 'package:aplikasi_gym/model/schedule.dart';

class Reminders implements WorkoutReminders {
  final calls = <String>[];
  Completer<void>? pending;
  bool fail = false;
  @override
  Future<void> sync(WorkoutSchedule s, {bool requestPermission = true}) async {
    calls.add('save:${s.id}');
    await pending?.future;
    if (fail) throw StateError('denied');
  }

  @override
  Future<void> cancelWorkoutReminders(String id) async {
    calls.add('delete:$id');
    if (fail) throw StateError('failed');
  }
}

void main() {
  test(
    'storage succeeds before reminders; warning preserves saved data and guard awaits reminders',
    () async {
      final repo = InMemoryScheduleRepository();
      final reminders = Reminders()..pending = Completer<void>();
      final c = ScheduleController(repository: repo, reminders: reminders);
      addTearDown(c.dispose);
      final s = WorkoutSchedule(
        id: 's',
        name: 'Gym',
        weekdays: [1],
        exercises: [
          const ScheduleExercise(
            name: 'Row',
            muscle: '',
            equipment: '',
            sets: 3,
            reps: 10,
          ),
        ],
      );
      final task = c.save(s);
      await Future<void>.delayed(Duration.zero);
      expect((await repo.watch().first).single.id, 's');
      expect(c.saving, true);
      expect(await c.delete('s'), false);
      reminders.fail = true;
      reminders.pending!.complete();
      expect(await task, true);
      expect(c.error, isEmpty);
      expect(c.reminderWarning, isNotEmpty);
      expect(await c.delete('s'), true);
      expect(await repo.watch().first, isEmpty);
      expect(c.reminderWarning, contains('dihapus'));
      expect(c.reminderWarning, contains('buka ulang'));
      expect(c.reminderWarning, isNot(contains('simpan ulang')));
      expect(reminders.calls, ['save:s', 'delete:s']);
    },
  );
}
