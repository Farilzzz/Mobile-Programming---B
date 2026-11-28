import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:aplikasi_gym/model/exercise_model.dart';
import 'package:aplikasi_gym/controller/exercise_controller.dart';
import 'package:aplikasi_gym/controller/workout_log_controller.dart';
import 'package:aplikasi_gym/controller/schedule_controller.dart';
import 'package:aplikasi_gym/service/schedule_repository.dart';
import 'package:aplikasi_gym/view/schedule/schedule_editor_page.dart';
import 'package:aplikasi_gym/view/workout/catalog_page.dart';
import 'package:aplikasi_gym/model/schedule.dart';

class DetailExercisePage extends StatefulWidget {
  final ExerciseModel exercise;
  final ScheduleController? scheduleController;

  const DetailExercisePage({
    super.key,
    required this.exercise,
    this.scheduleController,
  });

  @override
  State<DetailExercisePage> createState() => _DetailExercisePageState();
}

class _DetailExercisePageState extends State<DetailExercisePage> {
  final ExerciseController controller = Get.isRegistered<ExerciseController>()
      ? Get.find<ExerciseController>()
      : Get.put(ExerciseController());

  bool isExpanded = false;

  ExerciseModel get exercise => widget.exercise;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1C1C1E),
      appBar: AppBar(
        title: const Text(
          "Detail Latihan",
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        centerTitle: true,
        actions: [
          FavoriteButton(exercise: exercise),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFF00F0FF),
        label: const Text(
          'Add to Workout',
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
        ),
        icon: const Icon(Icons.add, color: Colors.black),
        onPressed: () => _showAddToWorkoutOptions(context),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 90),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 260,
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                color: Color(0xFF2C2C2E),
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(30),
                  bottomRight: Radius.circular(30),
                ),
              ),
              child: _exerciseVisual(),
            ),
            Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    exercise.formattedName,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (context, constraints) => Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _buildBadge(
                          const Color(0xFF00F0FF),
                          exercise.difficulty,
                          constraints.maxWidth,
                        ),
                        _buildBadge(
                          Colors.orange,
                          exercise.equipment,
                          constraints.maxWidth,
                        ),
                        if (exercise.bodyParts.isNotEmpty)
                          _buildBadge(
                            Colors.purpleAccent,
                            exercise.bodyParts.join(', '),
                            constraints.maxWidth,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  _buildInfoRow("Target", exercise.muscle),
                  if (exercise.secondaryMuscles.isNotEmpty)
                    _buildInfoRow(
                      "Sekunder",
                      exercise.secondaryMuscles.join(', '),
                    ),
                  if (exercise.type.isNotEmpty)
                    _buildInfoRow("Tipe", exercise.type),
                  if (exercise.safetyInfo.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    const Text(
                      "Catatan Keamanan:",
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      exercise.safetyInfo,
                      style: const TextStyle(
                        color: Colors.white70,
                        height: 1.4,
                      ),
                    ),
                  ],
                  const SizedBox(height: 22),
                  const Text(
                    "Cara Melakukan:",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2C2C2E),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (exercise.instructionsList.isNotEmpty)
                          ...exercise.instructionsList.map(
                            (step) => Padding(
                              padding: const EdgeInsets.only(bottom: 8.0),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    "• ",
                                    style: TextStyle(
                                      color: Color(0xFF00F0FF),
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Expanded(
                                    child: Text(
                                      step,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        color: Colors.white70,
                                        height: 1.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else if (exercise.instructions.isNotEmpty)
                          Text(
                            exercise.instructions,
                            textAlign: TextAlign.justify,
                            maxLines: isExpanded ? null : 4,
                            overflow: isExpanded
                                ? TextOverflow.visible
                                : TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              color: Colors.grey,
                              height: 1.6,
                            ),
                          )
                        else
                          const Text(
                            "Instruksi latihan tidak tersedia.",
                            style: TextStyle(color: Colors.grey, fontSize: 14),
                          ),
                        if (exercise.instructionsList.isEmpty &&
                            exercise.instructions.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          GestureDetector(
                            onTap: () {
                              setState(() {
                                isExpanded = !isExpanded;
                              });
                            },
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Text(
                                  isExpanded ? "Read Less" : "Read More",
                                  style: const TextStyle(
                                    color: Color(0xFF00F0FF),
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Icon(
                                  isExpanded
                                      ? Icons.keyboard_arrow_up
                                      : Icons.keyboard_arrow_down,
                                  color: const Color(0xFF00F0FF),
                                  size: 18,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _exerciseVisual() {
    final mediaList = exercise.images.isNotEmpty
        ? exercise.images
        : (exercise.gifUrl.isNotEmpty ? [exercise.gifUrl] : <String>[]);

    if (mediaList.isEmpty) {
      return Image.asset(
        controller.getImageAsset(exercise.muscle),
        fit: BoxFit.contain,
      );
    }

    return PageView.builder(
      itemCount: mediaList.length,
      itemBuilder: (_, index) => Image.network(
        mediaList[index],
        fit: BoxFit.contain,
        gaplessPlayback: true,
        loadingBuilder: (_, child, progress) => progress == null
            ? child
            : const Center(
                child: CircularProgressIndicator(color: Color(0xFF00F0FF)),
              ),
        errorBuilder: (context, error, stackTrace) => Image.asset(
          controller.getImageAsset(exercise.muscle),
          fit: BoxFit.contain,
        ),
      ),
    );
  }

  void _showAddToWorkoutOptions(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1C1C1E),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            20 + MediaQuery.of(sheetContext).viewInsets.bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Add to Workout',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  leading: const Icon(
                    Icons.calendar_month,
                    color: Color(0xFF00F0FF),
                  ),
                  title: const Text(
                    'Tambahkan ke Jadwal',
                    style: TextStyle(color: Colors.white),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _addToSchedule(context);
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.edit_note,
                    color: Color(0xFF00F0FF),
                  ),
                  title: const Text(
                    'Catat Latihan Sekarang',
                    style: TextStyle(color: Colors.white),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _showQuickLogDialog(
                      context,
                      Get.isRegistered<WorkoutLogController>()
                          ? Get.find<WorkoutLogController>()
                          : Get.put(WorkoutLogController()),
                      exercise.name,
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _addToSchedule(BuildContext context) async {
    final schedules =
        widget.scheduleController ??
        ScheduleController(repository: LocalScheduleRepository());
    final owned = widget.scheduleController == null;
    schedules.load();
    const cancelled = 'cancel';

    final selected = await showDialog<Object?>(
      context: context,
      builder: (ctx) => AnimatedBuilder(
        animation: schedules,
        builder: (context, child) => AlertDialog(
          backgroundColor: const Color(0xFF2C2C2E),
          title: const Text(
            'Add to Schedule',
            style: TextStyle(color: Colors.white),
          ),
          content: schedules.loading
              ? const SizedBox(
                  height: 60,
                  child: Center(
                    child: CircularProgressIndicator(color: Color(0xFF00F0FF)),
                  ),
                )
              : schedules.error.isNotEmpty
              ? SizedBox(
                  width: double.maxFinite,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        schedules.error,
                        style: const TextStyle(color: Colors.white70),
                      ),
                      TextButton(
                        onPressed: schedules.retry,
                        child: const Text('Coba Lagi'),
                      ),
                    ],
                  ),
                )
              : SizedBox(
                  width: double.maxFinite,
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      ListTile(
                        leading: const Icon(
                          Icons.add,
                          color: Color(0xFF00F0FF),
                        ),
                        title: const Text(
                          'Buat jadwal baru',
                          style: TextStyle(color: Colors.white),
                        ),
                        onTap: () => Navigator.pop(ctx, 'new'),
                      ),
                      for (final schedule in schedules.schedules)
                        ListTile(
                          title: Text(
                            schedule.name,
                            style: const TextStyle(color: Colors.white),
                          ),
                          subtitle: Text(
                            '${schedule.exercises.length} latihan',
                            style: const TextStyle(color: Colors.white70),
                          ),
                          onTap: () => Navigator.pop(ctx, schedule),
                        ),
                    ],
                  ),
                ),
        ),
      ),
    );

    if (!context.mounted ||
        selected == null ||
        selected == cancelled ||
        !schedules.isBound) {
      if (owned) schedules.dispose();
      return;
    }

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ScheduleEditorPage(
          controller: schedules,
          existing: selected is WorkoutSchedule ? selected : null,
          initialExercise: exercise,
        ),
      ),
    );

    if (owned) schedules.dispose();
  }

  void _showQuickLogDialog(
    BuildContext context,
    WorkoutLogController c,
    String exerciseName,
  ) {
    c.weightC.clear();
    c.repsC.clear();
    c.setsC.clear();

    Get.bottomSheet(
      Builder(
        builder: (sheetContext) {
          final bottomInset = MediaQuery.of(sheetContext).viewInsets.bottom;
          return Container(
            padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
            decoration: const BoxDecoration(
              color: Color(0xFF1C1C1E),
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Log: $exerciseName",
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    "Catat hasil latihanmu.",
                    style: TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(child: _inputField(c.weightC, "Kg")),
                      const SizedBox(width: 10),
                      Expanded(child: _inputField(c.repsC, "Reps")),
                      const SizedBox(width: 10),
                      Expanded(child: _inputField(c.setsC, "Sets")),
                    ],
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: Obx(
                      () => ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF00F0FF),
                          foregroundColor: Colors.black,
                        ),
                        onPressed: c.isLoading.value
                            ? null
                            : () => c.addLog(forcedName: exerciseName),
                        child: c.isLoading.value
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.black,
                                ),
                              )
                            : const Text(
                                "Save Log",
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            ),
          );
        },
      ),
      isScrollControlled: true,
    );
  }

  Widget _inputField(TextEditingController c, String hint) {
    return TextField(
      controller: c,
      keyboardType: TextInputType.number,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Colors.grey),
        filled: true,
        fillColor: const Color(0xFF2C2C2E),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 15,
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 70,
            child: Text(label, style: const TextStyle(color: Colors.grey)),
          ),
          const Text(": ", style: TextStyle(color: Colors.grey)),
          Expanded(
            child: Text(value, style: const TextStyle(color: Colors.white70)),
          ),
        ],
      ),
    );
  }

  Widget _buildBadge(Color color, String text, double maxWidth) {
    return Container(
      constraints: BoxConstraints(maxWidth: maxWidth),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color),
      ),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
      ),
    );
  }
}
