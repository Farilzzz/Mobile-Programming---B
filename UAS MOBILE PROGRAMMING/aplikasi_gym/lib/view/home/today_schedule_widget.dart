import 'package:flutter/material.dart';
import '../../controller/schedule_controller.dart';
import 'dart:async';
import '../schedule/schedule_list_page.dart';
import '../workout/active_workout_session_page.dart';
import '../../controller/workout_log_controller.dart';
import '../../model/schedule.dart';
import '../../model/workout_session_draft.dart';
import 'package:get/get.dart';

class TodayScheduleWidget extends StatefulWidget {
  final ScheduleController controller;
  final DateTime Function()? now;
  final VoidCallback? onOpenScheduleList;

  const TodayScheduleWidget({
    super.key,
    required this.controller,
    this.now,
    this.onOpenScheduleList,
  });

  @override
  State<TodayScheduleWidget> createState() => _TodayScheduleWidgetState();
}

class _TodayScheduleWidgetState extends State<TodayScheduleWidget>
    with WidgetsBindingObserver {
  Timer? timer;
  WorkoutSessionDraft? activeDraft;
  String? draftError;
  bool loadingDraft = false;
  bool openingSession = false;

  WorkoutLogController get _logController =>
      Get.isRegistered<WorkoutLogController>()
      ? Get.find<WorkoutLogController>()
      : Get.put(WorkoutLogController());

  Future<void> _loadDraft() async {
    if (mounted)
      setState(() {
        loadingDraft = true;
        draftError = null;
      });
    final data = await _logController.getActiveSession();
    if (!mounted) return;
    setState(() {
      loadingDraft = false;
      if (_logController.error.value.isNotEmpty) {
        draftError = _logController.error.value;
        activeDraft = null;
      } else {
        draftError = null;
        activeDraft = data == null
            ? null
            : WorkoutSessionDraft.fromMap(data['id'].toString(), data);
      }
    });
  }

  Future<void> _openWorkout(
    WorkoutSchedule schedule, {
    bool checkExisting = true,
  }) async {
    if (openingSession) return;
    openingSession = true;
    try {
      await _loadDraft();
      if (!mounted || draftError != null) return;
      final existing = activeDraft;
      if (existing != null && checkExisting) {
        final choice = await showDialog<String>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Sesi Latihan Tertunda'),
            content: Text(
              'Sesi "${existing.scheduleName}" belum selesai. Lanjutkan sesi lama atau buang untuk memulai baru?',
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
        if (!mounted || choice == null) return;
        if (choice == 'resume') {
          await _resumeDraft(existing);
          return;
        }
        if (choice == 'discard') {
          final confirmed = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Buang Draft?'),
              content: Text(
                'Yakin membuang sesi "${existing.scheduleName}"? Data latihan akan hilang.',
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
          if (confirmed != true || !mounted) return;
          try {
            await _logController.discardSession(existing.sessionId);
            if (mounted) setState(() => activeDraft = null);
          } catch (_) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Gagal membuang draft. Coba lagi.'),
                ),
              );
            }
            return;
          }
        }
      }
      if (!mounted) return;
      await _pushSession(schedule);
    } finally {
      openingSession = false;
    }
  }

  Future<void> _resumeDraft(WorkoutSessionDraft draft) async {
    if (openingSession && !mounted) return;
    final schedule = WorkoutSchedule(
      id: draft.scheduleId ?? draft.sessionId,
      name: draft.scheduleName,
      weekdays: [DateTime.now().weekday],
      exercises: draft.exercises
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
    await _pushSession(schedule, initialDraft: draft);
  }

  Future<void> _pushSession(
    WorkoutSchedule schedule, {
    WorkoutSessionDraft? initialDraft,
  }) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ActiveWorkoutSessionPage(
          schedule: schedule,
          initialDraft: initialDraft,
          onSaveDraft: (draft) => _logController.saveDraft(draft),
          onDiscard: (id) => _logController.discardSession(id),
          onComplete: (session) => _logController.saveSession(session),
        ),
      ),
    );
    if (mounted) await _loadDraft();
  }

  void scheduleMidnight() {
    timer?.cancel();
    final now = (widget.now ?? DateTime.now)();
    final next = DateTime(now.year, now.month, now.day + 1);
    timer = Timer(next.difference(now), () {
      if (mounted) {
        setState(() {});
        scheduleMidnight();
      }
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    scheduleMidnight();
    _loadDraft();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (mounted) {
        setState(() {});
        scheduleMidnight();
      }
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = (widget.now ?? DateTime.now)();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Dark cyan schedule shortcut card
        GestureDetector(
          onTap: () {
            if (widget.onOpenScheduleList != null) {
              widget.onOpenScheduleList!();
            } else {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      ScheduleListPage(controller: widget.controller),
                ),
              );
            }
          },
          child: Container(
            key: const Key('schedule-shortcut-card'),
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF004D40), // Dark cyan
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFF00838F), width: 1.5),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.calendar_month,
                    color: Colors.white,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'My Workout Schedule',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Atur jadwal latihan mingguan Anda',
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.arrow_forward_ios,
                  color: Colors.white70,
                  size: 16,
                ),
              ],
            ),
          ),
        ),

        if (loadingDraft)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Center(child: CircularProgressIndicator()),
          ),
        if (draftError != null)
          Card(
            color: const Color(0xFF3D2B2B),
            child: ListTile(
              leading: const Icon(
                Icons.error_outline,
                color: Colors.orangeAccent,
              ),
              title: const Text(
                'Draft latihan tidak dapat dimuat',
                style: TextStyle(color: Colors.white),
              ),
              subtitle: Text(
                draftError!,
                style: const TextStyle(color: Colors.white70),
              ),
              trailing: IconButton(
                tooltip: 'Coba muat draft lagi',
                icon: const Icon(Icons.refresh, color: Colors.white),
                onPressed: _loadDraft,
              ),
            ),
          ),
        if (activeDraft != null)
          Card(
            key: const Key('active-draft-card'),
            color: const Color(0xFF203C3C),
            child: ListTile(
              leading: const Icon(
                Icons.pause_circle_outline,
                color: Colors.cyanAccent,
              ),
              title: const Text(
                'Sesi latihan tersimpan',
                style: TextStyle(color: Colors.white),
              ),
              subtitle: Text(
                '${activeDraft!.scheduleName} • ${activeDraft!.accumulatedSeconds ~/ 60} menit aktif',
                style: const TextStyle(color: Colors.white70),
              ),
              trailing: Wrap(
                spacing: 4,
                children: [
                  TextButton(
                    key: const Key('resume-active-draft'),
                    onPressed: () => _resumeDraft(activeDraft!),
                    child: const Text('Lanjutkan'),
                  ),
                  TextButton(
                    key: const Key('discard-active-draft'),
                    onPressed: () async {
                      final draft = activeDraft!;
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Buang Draft?'),
                          content: Text(
                            'Yakin membuang sesi "${draft.scheduleName}"?',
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
                      if (ok != true || !context.mounted) return;
                      try {
                        await _logController.discardSession(draft.sessionId);
                        if (mounted) setState(() => activeDraft = null);
                      } catch (_) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Gagal membuang draft. Coba lagi.'),
                            ),
                          );
                        }
                      }
                    },
                    child: const Text('Buang'),
                  ),
                ],
              ),
            ),
          ),
        const Text(
          "Today's Workout",
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        const SizedBox(height: 10),

        AnimatedBuilder(
          animation: widget.controller,
          builder: (context, _) {
            if (widget.controller.loading) {
              return const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (widget.controller.error.isNotEmpty) {
              return Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    Text(
                      widget.controller.error,
                      style: const TextStyle(color: Colors.redAccent),
                    ),
                    TextButton(
                      onPressed: widget.controller.retry,
                      child: const Text('Coba Lagi'),
                    ),
                  ],
                ),
              );
            }

            final todays = widget.controller.schedules
                .where((s) => s.occursOn(now))
                .toList();

            if (todays.isEmpty) {
              return Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF2C2C2E),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'Tidak ada jadwal hari ini.',
                  style: TextStyle(color: Colors.white70),
                ),
              );
            }

            return Column(
              children: [
                for (final schedule in todays)
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2C2C2E),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          schedule.name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        ElevatedButton.icon(
                          key: Key('today-start-${schedule.id}'),
                          onPressed: () => _openWorkout(schedule),
                          icon: const Icon(Icons.play_arrow),
                          label: const Text('Start Workout'),
                        ),
                        for (final ex in schedule.exercises)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Text(
                              '${ex.name} • ${ex.sets} × ${ex.reps}${ex.weight == null ? '' : ' • ${ex.weight} kg'}',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 13,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
