import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:aplikasi_gym/service/local_database.dart';
import 'package:aplikasi_gym/service/schedule_repository.dart';
import 'package:aplikasi_gym/model/schedule.dart';

void main() {
  test(
    'v2 additive migration preserves legacy and round trips reminder edits',
    () async {
      sqfliteFfiInit();
      final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
      addTearDown(db.close);
      await db.execute(
        'CREATE TABLE schedules (id TEXT PRIMARY KEY, owner TEXT, name TEXT, weekdays TEXT, exercises TEXT, created_at TEXT, reminder_minutes INTEGER)',
      );
      final exercises = [
        {'name': 'Row', 'sets': 3, 'reps': 10},
      ];
      await db.insert('schedules', {
        'id': 'old',
        'owner': '',
        'name': 'Old',
        'weekdays': '[1]',
        'exercises': jsonEncode(exercises),
        'created_at': 'original',
      });
      await LocalDatabase.upgradeReminders(db);
      final repo = LocalScheduleRepository(dbProvider: () async => db);
      final old = (await repo.watch().first).single;
      expect(old.workoutMinutes, isNull);
      expect(old.reminderEnabled, false);
      await repo.save(
        WorkoutSchedule(
          id: old.id,
          name: old.name,
          weekdays: [1, 7],
          exercises: old.exercises,
          workoutMinutes: 15,
          reminderMinutes: 60,
          reminderEnabled: true,
        ),
      );
      final saved = (await repo.watch().first).single;
      expect(saved.workoutMinutes, 15);
      expect(saved.reminderMinutes, 60);
      expect(saved.reminderEnabled, true);
      expect((await db.query('schedules')).single['created_at'], 'original');
    },
  );
}
