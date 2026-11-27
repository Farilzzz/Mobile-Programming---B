import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:aplikasi_gym/service/schedule_repository.dart';
import 'package:aplikasi_gym/service/workout_log_repository.dart';
import 'package:aplikasi_gym/model/schedule.dart';
import 'package:aplikasi_gym/model/workout_session.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('LocalDatabase & SQLite Repositories', () {
    late Database testDb;
    late LocalScheduleRepository scheduleRepo;
    late LocalWorkoutLogRepository logRepo;

    setUp(() async {
      testDb = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, version) async {
            await db.execute('''
              CREATE TABLE schedules (
                id TEXT PRIMARY KEY,
                owner TEXT NOT NULL,
                name TEXT NOT NULL,
                weekdays TEXT NOT NULL,
                exercises TEXT NOT NULL,
                created_at TEXT NOT NULL,
                reminder_minutes INTEGER,
                workout_minutes INTEGER,
                reminder_enabled INTEGER NOT NULL DEFAULT 0
              )
            ''');
            await db.execute(
              'CREATE TABLE schedule_occurrences (schedule_id TEXT, status TEXT, due_at TEXT)',
            );
            await db.execute('''
              CREATE TABLE workout_logs (
                id TEXT PRIMARY KEY,
                owner TEXT NOT NULL,
                type TEXT NOT NULL,
                status TEXT,
                schedule_id TEXT,
                schedule_name TEXT,
                start_time TEXT,
                end_time TEXT,
                completed_at TEXT,
                created_at TEXT NOT NULL,
                accumulated_seconds INTEGER DEFAULT 0,
                duration_seconds INTEGER DEFAULT 0,
                exercises TEXT,
                metadata TEXT,
                exercise_name TEXT,
                sets INTEGER,
                reps INTEGER,
                weight_kg REAL
              )
            ''');
          },
        ),
      );

      scheduleRepo = LocalScheduleRepository(dbProvider: () async => testDb);
      logRepo = LocalWorkoutLogRepository(dbProvider: () async => testDb);
    });

    tearDown(() async {
      await testDb.close();
    });

    test('schedule CRUD works persistently across SQLite operations', () async {
      final scheduleId = scheduleRepo.newId();

      final schedule = WorkoutSchedule(
        id: scheduleId,
        name: 'Senin Pagi Dada & Trisep',
        weekdays: [1, 3, 5],
        exercises: [
          ScheduleExercise(
            name: 'Bench Press',
            muscle: 'chest',
            equipment: 'barbell',
            sets: 4,
            reps: 10,
            weight: 60.0,
          ),
        ],
      );

      // Save
      await scheduleRepo.save(schedule);

      // Read back via watch stream
      final items = await scheduleRepo.watch().first;
      expect(items.length, 1);
      expect(items.first.id, scheduleId);
      expect(items.first.name, 'Senin Pagi Dada & Trisep');
      expect(items.first.weekdays, [1, 3, 5]);
      expect(items.first.exercises.single.name, 'Bench Press');
      expect(items.first.exercises.single.weight, 60.0);

      // Delete
      await scheduleRepo.delete(scheduleId);
      final afterDelete = await scheduleRepo.watch().first;
      expect(afterDelete, isEmpty);
    });

    test(
      'workout session and manual log persistence with terminal safety',
      () async {
        final sessionId = logRepo.newId();

        final session = WorkoutSession(
          id: sessionId,
          name: 'Leg Day Blast',
          start: DateTime(2026, 11, 22, 10, 0),
          end: DateTime(2026, 11, 22, 11, 0),
          exercises: [
            SessionExercise.parse(
              name: 'Squat',
              targetSets: 4,
              targetReps: 12,
              targetWeight: 80,
              sets: '4',
              reps: '12',
              weight: '80',
            ),
          ],
        );

        // Save session
        await logRepo.saveSession(sessionId, session.toMap());

        final logs = await logRepo.watchLogs().first;
        expect(logs.length, 1);
        expect(logs.first['id'], sessionId);
        expect(logs.first['schedule_name'], 'Leg Day Blast');
        expect(logs.first['status'], 'completed');

        // Terminal safety: completed session cannot be overwritten by draft/pause
        await logRepo.saveDraft(sessionId, {
          'status': 'paused',
          'schedule_name': 'Hacked',
        });
        final logsAfterDraft = await logRepo.watchLogs().first;
        expect(logsAfterDraft.first['status'], 'completed');
        expect(logsAfterDraft.first['schedule_name'], 'Leg Day Blast');

        // Manual log
        await logRepo.addSingleLog({
          'exercise_name': 'Pull Up',
          'sets': 3,
          'reps': 10,
          'weight_kg': 0.0,
        });

        final allLogs = await logRepo.watchLogs().first;
        expect(allLogs.length, 2);
        expect(allLogs.any((l) => l['exercise_name'] == 'Pull Up'), isTrue);

        // Progress calculation
        final progress = WorkoutProgress.calculate(
          allLogs,
          DateTime(2026, 11, 22, 12, 0),
        );
        expect(progress.completedSessions, 1);
        expect(
          progress.loggedExercises,
          2,
        ); // 1 session exercise + 1 manual log
      },
    );
  });
}
