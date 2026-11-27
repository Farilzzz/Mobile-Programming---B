import 'package:flutter_test/flutter_test.dart';
import 'package:aplikasi_gym/model/schedule.dart';
import 'package:aplikasi_gym/service/schedule_repository.dart';

void main() {
  group('ScheduleRepository local CRUD', () {
    late InMemoryScheduleRepository repo;

    setUp(() {
      repo = InMemoryScheduleRepository();
    });

    WorkoutSchedule makeSchedule(String id, String name) {
      return WorkoutSchedule(
        id: id,
        name: name,
        weekdays: [1, 3],
        exercises: [
          ScheduleExercise.parse(
            name: 'Push Up',
            muscle: 'chest',
            equipment: 'bodyweight',
            sets: '3',
            reps: '12',
            weight: '',
          ),
        ],
      );
    }

    test('newId generates distinct IDs', () {
      final id1 = repo.newId();
      final id2 = repo.newId();
      expect(id1, isNot(id2));
    });

    test('all listeners observe the local schedules', () async {
      final schedA = makeSchedule('s1', 'Zebra Routine');
      final schedB = makeSchedule('s2', 'Alpha Routine');

      await repo.save(schedA);
      await repo.save(schedB);

      final userAStream = repo.watch();
      final userBStream = repo.watch();

      final userAList = await userAStream.first;
      final userBList = await userBStream.first;

      expect(userAList.map((s) => s.id), ['s2', 's1']);
      expect(userBList.map((s) => s.id), ['s2', 's1']);
    });

    test('watch sorts schedules case-insensitively by name', () async {
      await repo.save(makeSchedule('s1', 'Legs'));
      await repo.save(makeSchedule('s2', 'arms'));
      await repo.save(makeSchedule('s3', 'Chest'));

      final list = await repo.watch().first;
      expect(list.map((s) => s.name), ['arms', 'Chest', 'Legs']);
    });

    test('delete removes local ID', () async {
      final schedA = makeSchedule('shared-id', 'User A Plan');
      final schedB = makeSchedule('shared-id', 'User B Plan');

      await repo.save(schedA);
      await repo.save(schedB);

      await repo.delete('shared-id');

      final listA = await repo.watch().first;
      final listB = await repo.watch().first;

      expect(listA, isEmpty);
      expect(listB, isEmpty);
    });
  });
}
