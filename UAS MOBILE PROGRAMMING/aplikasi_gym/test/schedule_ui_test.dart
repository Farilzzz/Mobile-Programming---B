import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:aplikasi_gym/model/schedule.dart';
import 'package:aplikasi_gym/service/schedule_repository.dart';
import 'package:aplikasi_gym/controller/schedule_controller.dart';
import 'package:aplikasi_gym/view/schedule/schedule_list_page.dart';
import 'package:aplikasi_gym/view/schedule/schedule_editor_page.dart';
import 'package:aplikasi_gym/view/workout/detail_exercise_page.dart';
import 'package:aplikasi_gym/controller/exercise_controller.dart';
import 'package:aplikasi_gym/model/exercise_model.dart';

class MockRepo implements ScheduleRepository {
  final stream = StreamController<List<WorkoutSchedule>>.broadcast();
  final deleted = <String>[];
  final saved = <WorkoutSchedule>[];
  @override
  String newId() => 'sched-1';
  @override
  Stream<List<WorkoutSchedule>> watch() => stream.stream;
  @override
  Future<void> save(WorkoutSchedule schedule) async {
    saved.add(schedule);
    stream.add([schedule]);
  }

  @override
  Future<void> delete(String id) async {
    deleted.add(id);
  }
}

void main() {
  testWidgets('detail schedule load failure shows retry instead of choices', (
    t,
  ) async {
    final repo = MockRepo();
    final c = ScheduleController(repository: repo)..retry();
    Get.put(ExerciseController());
    await t.pumpWidget(
      GetMaterialApp(
        home: DetailExercisePage(
          exercise: const ExerciseModel(
            name: 'Row',
            muscle: 'back',
            equipment: 'cable',
            difficulty: '',
            instructions: '',
          ),
          scheduleController: c,
        ),
      ),
    );
    await t.tap(find.text('Add to Workout'));
    await t.pumpAndSettle();
    await t.tap(find.text('Tambahkan ke Jadwal'));
    await t.pump();
    repo.stream.addError(StateError('offline'));
    await t.pumpAndSettle();
    expect(find.textContaining('Gagal memuat jadwal'), findsOneWidget);
    expect(find.text('Buat jadwal baru'), findsNothing);
    await t.tap(find.text('Coba Lagi'));
    await t.pump();
    repo.stream.add([]);
    await t.pumpAndSettle();
    expect(find.text('Buat jadwal baru'), findsOneWidget);
    c.dispose();
    await repo.stream.close();
  });
  testWidgets('list creates and edits schedule via real navigation', (
    tester,
  ) async {
    final repo = MockRepo();
    final c = ScheduleController(repository: repo)..retry();
    const exercise = ExerciseModel(
      name: 'Squat',
      muscle: 'quadriceps',
      equipment: 'barbell',
      difficulty: '',
      instructions: '',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: ScheduleListPage(
          controller: c,
          pickExercise: (_) async => exercise,
        ),
      ),
    );
    repo.stream.add([]);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Buat Jadwal'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('schedule-name')), 'Leg Day');
    await tester.tap(find.text('Sen'));
    await tester.tap(find.byKey(const Key('workout-time')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Tambah Latihan'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Tambah Latihan'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Simpan'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Simpan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(repo.saved.single.name, 'Leg Day');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byIcon(Icons.edit_outlined),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('schedule-name')), 'Leg Day 2');
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Simpan'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Simpan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(repo.saved.last.id, repo.saved.first.id);
    expect(repo.saved.last.name, 'Leg Day 2');
    c.dispose();
  });
  testWidgets(
    'narrow editor validates then saves multi exercise snapshot with stable id',
    (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = MockRepo();
      final c = ScheduleController(repository: repo)..retry();
      const exercise = ExerciseModel(
        name: 'Squat',
        muscle: 'legs',
        equipment: 'barbell',
        difficulty: 'beginner',
        instructions: 'test',
      );
      await tester.pumpWidget(
        MaterialApp(
          home: ScheduleEditorPage(
            controller: c,
            initialExercise: exercise,
            pickExercise: (_) async => exercise,
          ),
        ),
      );
      await tester.scrollUntilVisible(
        find.text('Simpan'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Nama jadwal wajib'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const Key('schedule-name')),
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(find.byKey(const Key('schedule-name')), 'Legs');
      await tester.tap(find.text('Sen'));
      await tester.scrollUntilVisible(
        find.text('Tambah Latihan'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Tambah Latihan'));
      await tester.pumpAndSettle();
      expect(find.text('Squat'), findsNWidgets(2));
      await tester.scrollUntilVisible(
        find.text('Simpan'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Simpan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      c.dispose();
    },
  );
  testWidgets(
    'detail add to schedule dialog cancel does not navigate; new and existing open editor',
    (tester) async {
      final repo = InMemoryScheduleRepository();
      final c = ScheduleController(repository: repo)..retry();
      final existingPlan = WorkoutSchedule(
        id: 'existing-id',
        name: 'Existing Routine',
        weekdays: [2],
        exercises: [
          ScheduleExercise.parse(
            name: 'Existing Ex',
            muscle: 'chest',
            equipment: 'barbell',
            sets: '3',
            reps: '10',
            weight: '',
          ),
        ],
      );
      await repo.save(existingPlan);

      Get.put(ExerciseController());
      const newExercise = ExerciseModel(
        name: 'Pull Up',
        muscle: 'back',
        equipment: 'bodyweight',
        difficulty: 'intermediate',
        instructions: 'Pull up',
      );

      // 1. Cancel dialog flow
      await tester.pumpWidget(
        GetMaterialApp(
          home: DetailExercisePage(
            exercise: newExercise,
            scheduleController: c,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Add to Workout'));
      await tester.pumpAndSettle();
      expect(find.text('Catat Latihan Sekarang'), findsOneWidget);
      await tester.tap(find.text('Tambahkan ke Jadwal'));
      await tester.pumpAndSettle();
      expect(find.text('Buat jadwal baru'), findsOneWidget);

      // Tap outside/barrier or back to cancel
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      // Verify we are still on DetailExercisePage, not ScheduleEditorPage
      expect(find.text('Detail Latihan'), findsOneWidget);
      expect(find.text('Nama jadwal'), findsNothing);

      // 2. Select 'Buat jadwal baru'
      await tester.tap(find.text('Add to Workout'));
      await tester.pumpAndSettle();
      expect(find.text('Catat Latihan Sekarang'), findsOneWidget);
      await tester.tap(find.text('Tambahkan ke Jadwal'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Buat jadwal baru'));
      await tester.pumpAndSettle();
      // Now on ScheduleEditorPage (Jadwal Baru)
      expect(find.text('Jadwal Baru'), findsOneWidget);
      expect(find.text('Pull Up'), findsOneWidget); // Initial exercise present
      // Pop editor
      await tester.pageBack();
      await tester.pumpAndSettle();

      // 3. Select existing schedule
      await tester.tap(find.text('Add to Workout'));
      await tester.pumpAndSettle();
      expect(find.text('Catat Latihan Sekarang'), findsOneWidget);
      await tester.tap(find.text('Tambahkan ke Jadwal'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Existing Routine'));
      await tester.pumpAndSettle();
      // Now on ScheduleEditorPage (Edit Jadwal)
      expect(find.text('Edit Jadwal'), findsOneWidget);
      expect(find.text('Existing Ex'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Pull Up'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Pull Up'), findsOneWidget); // Appended

      c.dispose();
    },
  );

  setUp(() {
    Get.reset();
  });

  testWidgets(
    'ScheduleListPage shows loading then schedules and handles delete confirmation',
    (tester) async {
      final repo = MockRepo();
      final controller = ScheduleController(repository: repo);
      controller.retry();

      await tester.pumpWidget(
        GetMaterialApp(home: ScheduleListPage(controller: controller)),
      );

      // Initial loading indicator
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      final schedule = WorkoutSchedule(
        id: 's1',
        name: 'Push Day',
        weekdays: [1, 3, 5],
        exercises: [
          ScheduleExercise.parse(
            name: 'Bench Press',
            muscle: 'chest',
            equipment: 'barbell',
            sets: '4',
            reps: '8',
            weight: '60',
          ),
        ],
      );

      repo.stream.add([schedule]);
      await tester.pumpAndSettle();

      expect(find.text('Push Day'), findsOneWidget);
      expect(find.textContaining('Sen'), findsOneWidget);
      expect(find.textContaining('Bench Press'), findsOneWidget);

      // Tap delete icon to trigger confirmation dialog
      final deleteButton = find.byIcon(Icons.delete_outline);
      expect(deleteButton, findsOneWidget);
      await tester.tap(deleteButton);
      await tester.pumpAndSettle();

      expect(find.text('Hapus Jadwal'), findsOneWidget);
      expect(
        find.text('Yakin ingin menghapus jadwal "Push Day"?'),
        findsOneWidget,
      );

      // Confirm deletion
      await tester.tap(find.text('Hapus'));
      await tester.pumpAndSettle();

      expect(repo.deleted, contains('s1'));
    },
  );
}
