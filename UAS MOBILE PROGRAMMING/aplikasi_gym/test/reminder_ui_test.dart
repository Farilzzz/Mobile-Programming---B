import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aplikasi_gym/controller/schedule_controller.dart';
import 'package:aplikasi_gym/service/schedule_repository.dart';
import 'package:aplikasi_gym/model/schedule.dart';
import 'package:aplikasi_gym/view/schedule/schedule_editor_page.dart';

void main() {
  testWidgets(
    'legacy editor requires explicit time and exposes reminder controls',
    (t) async {
      final repo = InMemoryScheduleRepository();
      final c = ScheduleController(repository: repo)..load();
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
      await t.pumpWidget(
        MaterialApp(
          home: ScheduleEditorPage(controller: c, existing: s),
        ),
      );
      await t.scrollUntilVisible(
        find.text('Simpan'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Simpan'));
      await t.pumpAndSettle();
      await t.tap(find.text('Simpan'));
      await t.pumpAndSettle();
      expect(find.text('Pilih jam latihan terlebih dahulu'), findsOneWidget);
      await t.scrollUntilVisible(
        find.byKey(const Key('workout-time')),
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      await t.tap(find.byKey(const Key('workout-time')));
      await t.pumpAndSettle();
      expect(find.byType(TimePickerDialog), findsOneWidget);
      await t.tap(find.text('OK'));
      await t.pumpAndSettle();
      expect(find.byType(SwitchListTile), findsOneWidget);
      await t.scrollUntilVisible(
        find.text('Simpan'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Simpan'));
      await t.pumpAndSettle();
      await t.tap(find.text('Simpan'));
      await t.pumpAndSettle();
      expect((await repo.watch().first).single.workoutMinutes, isNotNull);
      c.dispose();
    },
  );
}
