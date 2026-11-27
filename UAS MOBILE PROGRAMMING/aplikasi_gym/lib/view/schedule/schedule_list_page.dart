import 'package:flutter/material.dart';

import '../../controller/schedule_controller.dart';
import '../../model/exercise_model.dart';

import 'schedule_editor_page.dart';

import '../workout/workout_session_launcher.dart';

const scheduleDays = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
ThemeData scheduleTheme() => ThemeData.dark().copyWith(
  scaffoldBackgroundColor: const Color(0xFF1C1C1E),
  colorScheme: const ColorScheme.dark(primary: Color(0xFF00F0FF)),
);

class ScheduleListPage extends StatelessWidget {
  final ScheduleController controller;
  final Future<ExerciseModel?> Function(BuildContext)? pickExercise;
  const ScheduleListPage({
    super.key,
    required this.controller,
    this.pickExercise,
  });
  @override
  Widget build(BuildContext context) => Theme(
    data: scheduleTheme(),
    child: Scaffold(
      appBar: AppBar(title: const Text('My Workout Schedule')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ScheduleEditorPage(
              controller: controller,
              pickExercise: pickExercise,
            ),
          ),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Buat Jadwal'),
      ),
      body: AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          if (controller.loading) {
            return const Center(child: CircularProgressIndicator());
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'Jadwal berulang setiap minggu • waktu lokal perangkat',
              ),
              if (controller.reminderWarning.isNotEmpty)
                Text(
                  controller.reminderWarning,
                  style: const TextStyle(color: Colors.amber),
                ),
              if (controller.error.isNotEmpty) ...[
                Text(controller.error),
                TextButton(
                  onPressed: controller.retry,
                  child: const Text('Coba Lagi'),
                ),
              ],
              if (controller.schedules.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('Belum ada jadwal. Buat jadwal pertama Anda.'),
                ),
              for (final s in controller.schedules)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.name,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        Text(
                          s.weekdays.map((d) => scheduleDays[d - 1]).join(', '),
                        ),
                        Text(
                          s.workoutMinutes == null
                              ? 'Jam belum diatur • edit jadwal'
                              : 'Jam ${TimeOfDay(hour: s.workoutMinutes! ~/ 60, minute: s.workoutMinutes! % 60).format(context)}',
                        ),
                        Text(
                          s.reminderEnabled
                              ? (s.reminderMinutes == 0
                                    ? 'Pengingat aktif • saat latihan dimulai'
                                    : 'Pengingat aktif • ${s.reminderMinutes} menit sebelumnya')
                              : 'Pengingat nonaktif',
                        ),
                        for (final e in s.exercises)
                          Text(
                            '${e.name} • ${e.sets} × ${e.reps}${e.weight == null ? '' : ' • ${e.weight} kg'}',
                          ),
                        ElevatedButton.icon(
                          key: Key('start-workout-${s.id}'),
                          onPressed: () => startWorkoutWithDraftCheck(
                            context: context,
                            schedule: s,
                            pickExercise: pickExercise,
                          ),
                          icon: const Icon(Icons.play_arrow),
                          label: const Text('Start Workout'),
                        ),
                        IconButton(
                          tooltip: 'Edit jadwal',
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: controller.saving
                              ? null
                              : () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => ScheduleEditorPage(
                                      controller: controller,
                                      existing: s,
                                      pickExercise: pickExercise,
                                    ),
                                  ),
                                ),
                        ),
                        IconButton(
                          tooltip: 'Hapus jadwal',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: controller.saving
                              ? null
                              : () async {
                                  final confirmed = await showDialog<bool>(
                                    context: context,
                                    builder: (ctx) => AlertDialog(
                                      title: const Text('Hapus Jadwal'),
                                      content: Text(
                                        'Yakin ingin menghapus jadwal "${s.name}"?',
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(ctx, false),
                                          child: const Text('Batal'),
                                        ),
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(ctx, true),
                                          child: const Text('Hapus'),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (confirmed == true) {
                                    final deleted = await controller.delete(
                                      s.id,
                                    );
                                    if (!deleted) return;
                                  }
                                },
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );
}
