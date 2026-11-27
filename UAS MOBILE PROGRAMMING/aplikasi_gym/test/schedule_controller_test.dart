import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:aplikasi_gym/model/schedule.dart';
import 'package:aplikasi_gym/service/schedule_repository.dart';
import 'package:aplikasi_gym/controller/schedule_controller.dart';

class FakeSchedules implements ScheduleRepository {
  final streams = <String, StreamController<List<WorkoutSchedule>>>{};
  final writes = <String>[];
  Future<void> Function()? write;
  int ids = 0;
  @override
  String newId() => 'id${++ids}';
  @override
  Stream<List<WorkoutSchedule>> watch() =>
      (streams['all'] ??= StreamController.broadcast()).stream;
  @override
  Future<void> save(WorkoutSchedule schedule) async {
    writes.add(schedule.id);
    await write?.call();
  }

  @override
  Future<void> delete(String id) async {
    writes.add('delete:$id');
    await write?.call();
  }
}

WorkoutSchedule sample([String id = 'one']) => WorkoutSchedule(
  id: id,
  name: 'Legs',
  weekdays: [1],
  exercises: [
    ScheduleExercise.parse(
      name: 'Squat',
      muscle: 'legs',
      equipment: 'barbell',
      sets: '3',
      reps: '10',
      weight: '0',
    ),
  ],
);
void main() {
  test(
    'Repeated reload cannot accept an old write or notify after dispose',
    () async {
      final repo = FakeSchedules();
      final pending = Completer<void>();
      repo.write = () => pending.future;
      final c = ScheduleController(repository: repo)..retry();
      final task = c.save(sample());
      c.retry();
      c.retry();
      pending.complete();
      expect(await task, isFalse);
      final pending2 = Completer<void>();
      repo.write = () => pending2.future;
      final task2 = c.save(sample());
      c.dispose();
      pending2.complete();
      expect(await task2, isFalse);
    },
  );
  test('initial read times out and retry recovers', () async {
    final repo = FakeSchedules();
    final c = ScheduleController(
      repository: repo,
      timeout: const Duration(milliseconds: 5),
    )..retry();
    await Future<void>.delayed(const Duration(milliseconds: 15));
    expect(c.loading, isFalse);
    expect(c.error, isNotEmpty);
    c.retry();
    repo.streams['all']!.add([sample()]);
    await Future<void>.delayed(Duration.zero);
    expect(c.error, isEmpty);
    expect(c.schedules.length, 1);
    c.dispose();
  });
  test(
    'reload clears data and discards stale responses, cleanup cancels listener',
    () async {
      final repo = FakeSchedules();
      final c = ScheduleController(repository: repo);
      c.retry();
      repo.streams['all']!.add([sample()]);
      await Future<void>.delayed(Duration.zero);
      expect(c.schedules.length, 1);
      c.retry();
      expect(c.schedules, isEmpty);
      repo.streams['all']!.add([sample()]);
      repo.streams['all']!.add([]);
      await Future<void>.delayed(Duration.zero);
      expect(c.schedules, isEmpty);
      expect(c.loading, isFalse);
      c.dispose();
      expect(repo.streams['all']!.hasListener, isFalse);
    },
  );
  test(
    'save/delete captures generation and concurrent write is refused',
    () async {
      final repo = FakeSchedules();
      final pending = Completer<void>();
      repo.write = () => pending.future;
      final c = ScheduleController(repository: repo)..retry();
      final id = c.newId();
      final task = c.save(sample(id));
      expect(c.saving, isTrue);
      expect(await c.save(sample(id)), isFalse);
      c.retry();
      pending.complete();
      expect(await task, isFalse);
      expect(repo.writes, [id]);
      repo.write = null;
      expect(await c.delete(id), isTrue);
      expect(repo.writes.last, 'delete:$id');
      c.dispose();
    },
  );
  test(
    'slow storage keeps write guard until underlying operation completes',
    () async {
      final pending = Completer<void>();
      final repo = FakeSchedules()..write = () => pending.future;
      final c = ScheduleController(
        repository: repo,
        timeout: const Duration(milliseconds: 5),
      )..retry();
      final id = c.newId();
      final task = c.save(sample(id));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(c.saving, isTrue);
      expect(await c.save(sample(id)), isFalse);
      pending.complete();
      expect(await task, isTrue);
      expect(repo.writes, [id]);
      expect(c.saving, isFalse);
      c.dispose();
    },
  );
  test(
    'stream error/retry and write error expose recoverable states',
    () async {
      final repo = FakeSchedules();
      final c = ScheduleController(repository: repo)..retry();
      repo.streams['all']!.addError(StateError('denied'));
      await Future<void>.delayed(Duration.zero);
      expect(c.error, isNotEmpty);
      expect(c.loading, isFalse);
      c.retry();
      expect(c.loading, isTrue);
      repo.streams['all']!.add([sample()]);
      await Future<void>.delayed(Duration.zero);
      expect(c.error, isEmpty);
      repo.write = () async => throw StateError('denied');
      expect(await c.save(sample()), isFalse);
      expect(c.saving, isFalse);
      expect(c.error, contains('Gagal'));
      c.dispose();
    },
  );
}
