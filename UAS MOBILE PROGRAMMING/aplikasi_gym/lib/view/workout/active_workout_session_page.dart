import 'dart:async';
import 'package:flutter/material.dart';
import '../../model/schedule.dart';
import '../../model/workout_session.dart';
import '../../model/workout_session_draft.dart';
import '../../model/active_workout_clock.dart';
import '../../model/exercise_model.dart';
import '../schedule/schedule_exercise_picker_page.dart';

class ActiveWorkoutSessionPage extends StatefulWidget {
  final WorkoutSchedule schedule;
  final Future<bool> Function(WorkoutSession) onComplete;
  final String? sessionId;
  final DateTime Function()? clock;
  final Future<ExerciseModel?> Function(BuildContext context)? pickExercise;
  final Future<bool> Function(WorkoutSessionDraft draft)? onSaveDraft;
  final Future<void> Function(String sessionId)? onDiscard;
  final WorkoutSessionDraft? initialDraft;

  const ActiveWorkoutSessionPage({
    super.key,
    required this.schedule,
    required this.onComplete,
    this.sessionId,
    this.clock,
    this.pickExercise,
    this.onSaveDraft,
    this.onDiscard,
    this.initialDraft,
  });
  @override
  State<ActiveWorkoutSessionPage> createState() =>
      _ActiveWorkoutSessionPageState();
}

class _ActiveWorkoutSessionPageState extends State<ActiveWorkoutSessionPage>
    with WidgetsBindingObserver {
  late final DateTime start;
  late final String sessionId;
  late final List<_Row> rows;
  late final ActiveWorkoutClock activeClock;
  bool saving = false;
  bool paused = false;
  bool _leaving = false;
  bool _guardOpen = false;
  bool _completedSuccess = false;
  bool _confirming = false;
  Timer? _timer;
  Duration elapsed = Duration.zero;
  WorkoutSession? _attempt;
  DateTime _now() => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.initialDraft != null) {
      final d = widget.initialDraft!;
      start = d.startTime;
      sessionId = d.sessionId;
      activeClock = ActiveWorkoutClock(
        now: _now,
        accumulated: Duration(seconds: d.accumulatedSeconds),
      );
      rows = d.exercises.isNotEmpty
          ? d.exercises.map((e) => _Row.fromDraft(e)).toList()
          : widget.schedule.exercises.map((e) => _Row(e)).toList();
    } else {
      start = _now();
      sessionId =
          widget.sessionId ??
          'session_${DateTime.now().microsecondsSinceEpoch}_${identityHashCode(this)}';
      activeClock = ActiveWorkoutClock(now: _now);
      rows = widget.schedule.exercises.map((e) => _Row(e)).toList();
    }
    elapsed = activeClock.elapsed;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _attempt == null) {
        setState(() => elapsed = activeClock.elapsed);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      activeClock.pause();
      if (!_leaving && _attempt == null && widget.onSaveDraft != null) {
        widget.onSaveDraft!(_buildDraft(status: 'paused'));
      }
    } else if (state == AppLifecycleState.resumed) {
      if (!paused && _attempt == null && !_leaving) {
        activeClock.resume();
      }
    }
    if (mounted) setState(() => elapsed = activeClock.elapsed);
  }

  WorkoutSessionDraft _buildDraft({String status = 'paused'}) {
    return WorkoutSessionDraft(
      sessionId: sessionId,
      scheduleId: widget.schedule.id,
      scheduleName: widget.schedule.name,
      startTime: start,
      accumulatedSeconds: activeClock.elapsed.inSeconds,
      pausedAt: _now(),
      status: status,
      exercises: rows.map((r) => r.toDraftExercise()).toList(),
    );
  }

  Future<void> _handleLeaveRequest() async {
    if (_leaving || _guardOpen || saving || _confirming) return;
    _guardOpen = true;
    try {
      activeClock.pause();
      final choice = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: const Text('Tinggalkan Sesi?'),
          content: Text(
            'Sesi "${widget.schedule.name}" sedang berjalan. Pilih tindakan:',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'continue'),
              child: const Text('Lanjutkan Latihan'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, 'draft'),
              child: const Text('Simpan sebagai Draft'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'discard'),
              style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
              child: const Text('Buang Sesi'),
            ),
          ],
        ),
      );

      if (!mounted) return;

      if (choice == 'continue' || choice == null) {
        activeClock.resume();
        return;
      }

      if (choice == 'draft') {
        final draft = _buildDraft(status: 'paused');
        setState(() => saving = true);
        bool success = false;
        try {
          if (widget.onSaveDraft != null) {
            success = await widget.onSaveDraft!(draft);
          } else {
            success = false;
          }
        } catch (_) {
          success = false;
        } finally {
          if (mounted) setState(() => saving = false);
        }

        if (!mounted) return;
        if (success) {
          _leaving = true;
          Navigator.of(context).pop();
        } else {
          activeClock.resume();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Gagal menyimpan draft. Tetap di sesi agar data tidak hilang.',
              ),
            ),
          );
        }
        return;
      }

      if (choice == 'discard') {
        final confirmed = await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            title: const Text('Buang Sesi Latihan?'),
            content: Text(
              'Yakin ingin membuang sesi "${widget.schedule.name}"? Semua progres yang belum disimpan akan dihapus secara permanen.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.redAccent,
                ),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Buang'),
              ),
            ],
          ),
        );

        if (!mounted) return;
        if (confirmed == true) {
          if (widget.onDiscard != null) {
            await widget.onDiscard!(sessionId);
          }
          _leaving = true;
          if (mounted) Navigator.of(context).pop();
        } else {
          activeClock.resume();
        }
      }
    } finally {
      _guardOpen = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    for (final r in rows) {
      r.dispose();
    }
    super.dispose();
  }

  Future<void> complete() async {
    if (saving || _confirming) return;
    _confirming = true;
    try {
      if (_attempt == null && !rows.any((r) => r.completed)) {
        throw const FormatException('Tandai setidaknya satu latihan Completed');
      }
      final session =
          _attempt ??
          WorkoutSession(
            id: sessionId,
            name: widget.schedule.name,
            scheduleId: widget.schedule.id,
            start: start,
            end: start.add(activeClock.elapsed),
            exercises: rows
                .where((r) => r.completed)
                .map((r) => r.value)
                .toList(),
          );
      if (_attempt == null) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Selesaikan latihan?'),
            content: Text(
              '${session.name}\n${session.exercises.length} latihan • ${session.totalSets} sets • ${session.totalReps} reps\n${formatWorkoutDuration(session.duration)}',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Batal'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Selesaikan'),
              ),
            ],
          ),
        );
        if (confirmed != true || !mounted) return;
      }
      _attempt = session;
      _timer?.cancel();
      activeClock.pause();
      elapsed = session.duration;
      setState(() => saving = true);
      final success = await widget.onComplete(session);
      if (!mounted) return;
      if (success) {
        _completedSuccess = true;
        _leaving = true;
        Navigator.pop(context);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Belum ada konfirmasi. Periksa History sebelum retry; ID yang sama digunakan.',
            ),
          ),
        );
      }
    } on FormatException catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      _confirming = false;
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _leaving || (_attempt != null && _completedSuccess),
    onPopInvokedWithResult: (didPop, result) async {
      if (didPop) return;
      await _handleLeaveRequest();
    },
    child: Theme(
      data: ThemeData.dark().copyWith(
        colorScheme: const ColorScheme.dark(primary: Color(0xFF00F0FF)),
      ),
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.schedule.name),
          leading: BackButton(onPressed: () => _handleLeaveRequest()),
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Started ${TimeOfDay.fromDateTime(start).format(context)}',
              key: const Key('session-start-time'),
            ),
            Text(
              'Elapsed: ${formatWorkoutDuration(elapsed)}',
              key: const Key('session-timer'),
            ),
            const SizedBox(height: 12),
            ...rows.map(
              (r) => Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: r.name,
                        enabled: !saving && _attempt == null,
                        decoration: const InputDecoration(
                          labelText: 'Exercise Name',
                        ),
                      ),
                      CheckboxListTile(
                        title: const Text('Completed'),
                        value: r.completed,
                        onChanged: saving || _attempt != null
                            ? null
                            : (v) => setState(() => r.completed = v ?? false),
                      ),
                      Text(
                        'Target: ${r.e.sets} × ${r.e.reps}${r.e.weight == null ? '' : ' • ${r.e.weight} kg'}',
                      ),
                      Row(
                        children: [
                          _field(r.sets, 'Sets'),
                          _field(r.reps, 'Reps'),
                          _field(r.weight, 'Weight'),
                        ],
                      ),
                      TextField(
                        controller: r.notes,
                        enabled: !saving && _attempt == null,
                        decoration: const InputDecoration(
                          labelText: 'Notes (optional)',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            OutlinedButton.icon(
              onPressed: saving || _attempt != null
                  ? null
                  : _addExerciseFromPicker,
              icon: const Icon(Icons.add),
              label: const Text('Add Exercise'),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              key: const Key('complete-workout'),
              onPressed: saving ? null : complete,
              child: Text(saving ? 'Saving...' : 'Complete Workout'),
            ),
          ],
        ),
      ),
    ),
  );
  Future<void> _addExerciseFromPicker() async {
    final picker = widget.pickExercise ?? _defaultPicker;
    final picked = await picker(context);
    if (picked == null || !mounted) return;
    final exists = rows.any(
      (r) =>
          r.name.text.trim().toLowerCase() == picked.name.trim().toLowerCase(),
    );
    if (exists) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Latihan "${picked.name}" sudah ada di sesi ini.'),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }
    setState(() {
      rows.add(
        _Row(
          ScheduleExercise(
            name: picked.name,
            muscle: picked.muscle,
            equipment: picked.equipment,
            sets: 3,
            reps: 10,
          ),
        ),
      );
    });
  }

  Future<ExerciseModel?> _defaultPicker(BuildContext context) =>
      Navigator.push<ExerciseModel>(
        context,
        MaterialPageRoute(builder: (_) => const ScheduleExercisePickerPage()),
      );

  Widget _field(TextEditingController c, String label) => Expanded(
    child: Padding(
      padding: const EdgeInsets.all(4),
      child: TextField(
        controller: c,
        enabled: !saving && _attempt == null,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: label),
      ),
    ),
  );
}

class _Row {
  final ScheduleExercise e;
  bool completed = false;
  final name = TextEditingController();
  final sets = TextEditingController(),
      reps = TextEditingController(),
      weight = TextEditingController(),
      notes = TextEditingController();
  _Row(this.e) {
    name.text = e.name;
    sets.text = '${e.sets}';
    reps.text = '${e.reps}';
    weight.text = e.weight?.toString() ?? '';
  }
  factory _Row.fromDraft(DraftExercise d) {
    final row = _Row(
      ScheduleExercise(
        name: d.name,
        muscle: d.muscle,
        equipment: d.equipment,
        sets: d.targetSets,
        reps: d.targetReps,
        weight: d.targetWeight,
      ),
    );
    row.sets.text = d.setsRaw;
    row.reps.text = d.repsRaw;
    row.weight.text = d.weightRaw;
    row.notes.text = d.notes;
    row.completed = d.completed;
    return row;
  }
  DraftExercise toDraftExercise() => DraftExercise(
    name: name.text,
    completed: completed,
    setsRaw: sets.text,
    repsRaw: reps.text,
    weightRaw: weight.text,
    notes: notes.text,
    targetSets: e.sets,
    targetReps: e.reps,
    targetWeight: e.weight,
    muscle: e.muscle,
    equipment: e.equipment,
  );
  SessionExercise get value => SessionExercise.parse(
    name: name.text,
    targetSets: e.sets,
    targetReps: e.reps,
    targetWeight: e.weight,
    sets: sets.text,
    reps: reps.text,
    weight: weight.text,
    notes: notes.text,
    muscle: e.muscle,
    equipment: e.equipment,
  );
  void dispose() {
    name.dispose();
    sets.dispose();
    reps.dispose();
    weight.dispose();
    notes.dispose();
  }
}
