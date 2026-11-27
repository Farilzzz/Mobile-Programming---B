import 'package:flutter/material.dart';
import '../../controller/schedule_controller.dart';
import '../../model/exercise_model.dart';
import '../../model/schedule.dart';
import '../../service/notification_service.dart';
import 'schedule_list_page.dart';
import 'schedule_exercise_picker_page.dart';

class ScheduleEditorPage extends StatefulWidget {
  final ScheduleController controller;
  final Future<ExerciseModel?> Function(BuildContext)? pickExercise;
  final ExerciseModel? initialExercise;
  final WorkoutSchedule? existing;
  const ScheduleEditorPage({
    super.key,
    required this.controller,
    this.pickExercise,
    this.initialExercise,
    this.existing,
  });
  @override
  State<ScheduleEditorPage> createState() => _ScheduleEditorPageState();
}

class _ScheduleEditorPageState extends State<ScheduleEditorPage> {
  final name = TextEditingController();
  final days = <int>{};
  final exercises =
      <
        ({
          ExerciseModel exercise,
          TextEditingController sets,
          TextEditingController reps,
          TextEditingController weight,
        })
      >[];
  String error = '';
  TimeOfDay? workoutTime;
  int reminderMinutes = 30;
  bool reminderEnabled = false;
  bool testingNotification = false;
  late final String _scheduleId;
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
    final old = widget.existing;
    _scheduleId = old?.id ?? widget.controller.newId();
    name.text = old?.name ?? '';
    final minutes = old?.workoutMinutes;
    if (minutes != null) {
      workoutTime = TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);
    }
    reminderMinutes = old?.reminderMinutes ?? 30;
    reminderEnabled = old?.reminderEnabled ?? false;
    days.addAll(old?.weekdays ?? []);
    for (final e in old?.exercises ?? []) {
      _add(
        e.exercise,
        e.sets.toString(),
        e.reps.toString(),
        e.weight?.toString() ?? '',
      );
    }
    if (widget.initialExercise != null) _addExercise(widget.initialExercise!);
  }

  void _add(ExerciseModel exercise, String sets, String reps, String weight) {
    exercises.add((
      exercise: exercise,
      sets: TextEditingController(text: sets),
      reps: TextEditingController(text: reps),
      weight: TextEditingController(text: weight),
    ));
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _addExercise(ExerciseModel e) => _add(e, '3', '10', '');
  Future<void> _pick() async {
    final picked = await (widget.pickExercise ?? _defaultPicker)(context);
    if (picked != null && mounted) setState(() => _addExercise(picked));
  }

  Future<ExerciseModel?> _defaultPicker(BuildContext context) =>
      Navigator.push<ExerciseModel>(
        context,
        MaterialPageRoute(builder: (_) => const ScheduleExercisePickerPage()),
      );
  Future<void> _save() async {
    setState(() => error = '');
    try {
      final parsed = exercises
          .map(
            (r) => ScheduleExercise.parse(
              exerciseId: r.exercise.exerciseId,
              snapshot: r.exercise.toMap(),
              name: r.exercise.name,
              muscle: r.exercise.muscle,
              equipment: r.exercise.equipment,
              sets: r.sets.text,
              reps: r.reps.text,
              weight: r.weight.text,
            ),
          )
          .toList();
      final schedule = WorkoutSchedule(
        id: _scheduleId,
        name: name.text,
        weekdays: days.toList()..sort(),
        exercises: parsed,
        workoutMinutes: workoutTime == null
            ? null
            : workoutTime!.hour * 60 + workoutTime!.minute,
        reminderMinutes: reminderMinutes,
        reminderEnabled: reminderEnabled,
      );
      if (workoutTime == null) {
        throw const FormatException('Pilih jam latihan terlebih dahulu');
      }
      final ok = await widget.controller.save(schedule);
      if (ok && mounted) {
        if (widget.controller.reminderWarning.isNotEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(widget.controller.reminderWarning)),
          );
        }
        if (mounted) Navigator.pop(context, true);
      } else if (mounted) {
        setState(() => error = widget.controller.error);
      }
    } on FormatException catch (e) {
      setState(() => error = e.message);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    name.dispose();
    for (final r in exercises) {
      r.sets.dispose();
      r.reps.dispose();
      r.weight.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: scheduleTheme(),
    child: Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? 'Jadwal Baru' : 'Edit Jadwal'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            key: const Key('schedule-name'),
            controller: name,
            decoration: const InputDecoration(labelText: 'Nama jadwal'),
          ),
          const SizedBox(height: 16),
          const Text('Hari berulang setiap minggu'),
          Wrap(
            spacing: 6,
            children: [
              for (var d = 1; d <= 7; d++)
                FilterChip(
                  label: Text(scheduleDays[d - 1]),
                  selected: days.contains(d),
                  onSelected: (v) =>
                      setState(() => v ? days.add(d) : days.remove(d)),
                ),
            ],
          ),
          ListTile(
            key: const Key('workout-time'),
            contentPadding: EdgeInsets.zero,
            title: const Text('Jam latihan (wajib)'),
            subtitle: Text(workoutTime?.format(context) ?? 'Belum diatur'),
            trailing: const Icon(Icons.access_time),
            onTap: widget.controller.saving
                ? null
                : () async {
                    final picked = await showTimePicker(
                      context: context,
                      initialTime:
                          workoutTime ?? const TimeOfDay(hour: 7, minute: 0),
                    );
                    if (picked != null && mounted) {
                      setState(() => workoutTime = picked);
                    }
                  },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Aktifkan pengingat'),
            value: reminderEnabled,
            onChanged: widget.controller.saving
                ? null
                : (value) => setState(() => reminderEnabled = value),
          ),
          DropdownButtonFormField<int>(
            isExpanded: true,
            initialValue: reminderMinutes,
            decoration: const InputDecoration(
              labelText: 'Ingatkan sebelum latihan',
            ),
            items: [
              for (final m in [0, 15, 30, 60])
                DropdownMenuItem(
                  value: m,
                  child: Text(
                    m == 0 ? 'Saat latihan dimulai' : '$m menit sebelumnya',
                  ),
                ),
            ],
            onChanged: widget.controller.saving
                ? null
                : (value) => setState(() => reminderMinutes = value!),
          ),
          const Text(
            'Pengingat memakai waktu lokal. Android dapat menunda notifikasi saat hemat baterai. Setelah mengganti zona waktu, buka aplikasi kembali.',
          ),
          TextButton.icon(
            onPressed: widget.controller.saving || testingNotification
                ? null
                : () async {
                    setState(() => testingNotification = true);
                    var message =
                        'Permintaan tes notifikasi dikirim. Periksa panel notifikasi; tampilnya notifikasi bergantung izin dan pengaturan perangkat.';
                    try {
                      await NotificationService.instance
                          .showImmediateNotification();
                    } catch (_) {
                      message =
                          'Tes tidak dapat dikirim. Periksa izin notifikasi; pengingat hanya didukung di Android.';
                    }
                    if (!mounted || !context.mounted) return;
                    setState(() => testingNotification = false);
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(SnackBar(content: Text(message)));
                  },
            icon: const Icon(Icons.notifications_outlined),
            label: const Text('Tes notifikasi'),
          ),
          for (var i = 0; i < exercises.length; i++)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  children: [
                    Text(exercises[i].exercise.name),
                    Wrap(
                      children: [
                        SizedBox(
                          width: 80,
                          child: TextField(
                            controller: exercises[i].sets,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Sets',
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 80,
                          child: TextField(
                            controller: exercises[i].reps,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Reps',
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 95,
                          child: TextField(
                            controller: exercises[i].weight,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Kg (opsional)',
                            ),
                          ),
                        ),
                      ],
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: IconButton(
                        icon: const Icon(Icons.remove_circle_outline),
                        onPressed: () => setState(() {
                          final removed = exercises.removeAt(i);
                          removed.sets.dispose();
                          removed.reps.dispose();
                          removed.weight.dispose();
                        }),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          OutlinedButton.icon(
            onPressed: _pick,
            icon: const Icon(Icons.add),
            label: const Text('Tambah Latihan'),
          ),
          if (error.isNotEmpty)
            Text(error, style: const TextStyle(color: Colors.redAccent)),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: widget.controller.saving ? null : _save,
            child: const Text('Simpan'),
          ),
        ],
      ),
    ),
  );
}
