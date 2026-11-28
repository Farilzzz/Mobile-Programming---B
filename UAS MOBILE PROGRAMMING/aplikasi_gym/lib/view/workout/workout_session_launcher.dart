import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../controller/workout_log_controller.dart';
import '../../model/exercise_model.dart';
import '../../model/schedule.dart';
import '../../model/workout_session_draft.dart';
import 'active_workout_session_page.dart';

Future<void> startWorkoutWithDraftCheck({
  required BuildContext context,
  required WorkoutSchedule schedule,
  WorkoutLogController? logController,
  DateTime Function()? clock,
  Future<ExerciseModel?> Function(BuildContext)? pickExercise,
}) async {
  final WorkoutLogController controller =
      logController ??
      (Get.isRegistered<WorkoutLogController>()
          ? Get.find<WorkoutLogController>()
          : Get.put(WorkoutLogController()));

  final activeData = await controller.getActiveSession();
  if (!context.mounted) return;

  if (activeData != null) {
    final existingDraft = WorkoutSessionDraft.fromMap(
      activeData['id']?.toString() ?? '',
      activeData,
    );

    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sesi Latihan Tertunda'),
        content: Text(
          'Sesi "${existingDraft.scheduleName}" belum selesai. Lanjutkan sesi lama atau buang untuk memulai baru?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, null),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'resume'),
            child: const Text('Lanjutkan Sesi Lama'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'discard'),
            child: const Text('Buang & Mulai Baru'),
          ),
        ],
      ),
    );

    if (!context.mounted || choice == null) return;

    if (choice == 'resume') {
      final resumeSchedule = WorkoutSchedule(
        id: existingDraft.scheduleId ?? existingDraft.sessionId,
        name: existingDraft.scheduleName,
        weekdays: [DateTime.now().weekday],
        exercises: existingDraft.exercises
            .map(
              (e) => ScheduleExercise(
                name: e.name,
                muscle: e.muscle,
                equipment: e.equipment,
                sets: e.targetSets,
                reps: e.targetReps,
                weight: e.targetWeight,
              ),
            )
            .toList(),
      );

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ActiveWorkoutSessionPage(
            schedule: resumeSchedule,
            initialDraft: existingDraft,
            clock: clock,
            pickExercise: pickExercise,
            onSaveDraft: (draft) => controller.saveDraft(draft),
            onDiscard: (id) => controller.discardSession(id),
            onComplete: (session) => controller.saveSession(session),
          ),
        ),
      );
      return;
    }

    if (choice == 'discard') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Buang Draft?'),
          content: Text(
            'Yakin membuang sesi "${existingDraft.scheduleName}"? Data latihan akan hilang.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Buang'),
            ),
          ],
        ),
      );

      if (confirmed != true || !context.mounted) return;

      try {
        await controller.discardSession(existingDraft.sessionId);
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Gagal membuang draft. Coba lagi.')),
          );
        }
        return;
      }
    }
  }

  if (!context.mounted) return;

  await Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => ActiveWorkoutSessionPage(
        schedule: schedule,
        clock: clock,
        pickExercise: pickExercise,
        onSaveDraft: (draft) => controller.saveDraft(draft),
        onDiscard: (id) => controller.discardSession(id),
        onComplete: (session) => controller.saveSession(session),
      ),
    ),
  );
}
