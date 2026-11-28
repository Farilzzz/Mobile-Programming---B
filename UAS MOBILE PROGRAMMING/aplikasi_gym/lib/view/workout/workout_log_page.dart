import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../controller/workout_log_controller.dart';
import '../../model/workout_session.dart';
import 'workout_session_detail_page.dart';
import '../../model/exercise_model.dart';
import 'catalog_page.dart';

/// Status label & styling for session history cards
class _StatusInfo {
  final String label;
  final Color color;
  final IconData icon;
  const _StatusInfo(this.label, this.color, this.icon);
}

_StatusInfo _resolveStatus(String? status) {
  switch (status) {
    case 'completed':
      return const _StatusInfo(
        'Selesai',
        Color(0xFF00C853),
        Icons.check_circle,
      );
    case 'cancelled':
      return const _StatusInfo('Dibatalkan', Colors.orangeAccent, Icons.cancel);
    case 'missed':
      return const _StatusInfo('Terlewat', Colors.redAccent, Icons.alarm_off);
    case 'scheduled':
    case 'paused':
    case 'in_progress':
    case 'draft':
    case 'active':
      return const _StatusInfo(
        'Belum Latihan',
        Colors.blueAccent,
        Icons.access_time,
      );
    default:
      // Legacy rows without status = completed
      if (status == null || status.isEmpty) {
        return const _StatusInfo(
          'Selesai',
          Color(0xFF00C853),
          Icons.check_circle,
        );
      }
      return _StatusInfo(status, Colors.grey, Icons.help_outline);
  }
}

class WorkoutLogPage extends StatefulWidget {
  const WorkoutLogPage({super.key});

  @override
  State<WorkoutLogPage> createState() => _WorkoutLogPageState();
}

class _WorkoutLogPageState extends State<WorkoutLogPage> {
  @override
  void initState() {
    super.initState();
    if (Get.isRegistered<WorkoutLogController>())
      Get.find<WorkoutLogController>().fetchLogs();
  }

  @override
  Widget build(BuildContext context) {
    final c = Get.isRegistered<WorkoutLogController>()
        ? Get.find<WorkoutLogController>()
        : Get.put(WorkoutLogController());

    return Scaffold(
      backgroundColor: const Color(0xFF1C1C1E),
      appBar: AppBar(
        title: const Text(
          'Workout History',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: const Color(0xFF1C1C1E),
        iconTheme: const IconThemeData(color: Colors.white),
        centerTitle: true,
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFF00F0FF),
        onPressed: () => _showManualLogDialog(context, c),
        icon: const Icon(Icons.add, color: Colors.black),
        label: const Text(
          'Manual Log',
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
        ),
      ),
      body: Obx(() {
        final progress = WorkoutProgress.calculate(c.logList, DateTime.now());
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
          children: [
            _buildStatsHeader(progress),
            const SizedBox(height: 16),
            if (c.error.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  c.error.value,
                  style: const TextStyle(color: Colors.redAccent),
                ),
              ),
            if (c.logList.isEmpty)
              const Padding(
                padding: EdgeInsets.all(40),
                child: Center(
                  child: Text(
                    'Belum ada latihan tercatat.',
                    style: TextStyle(color: Colors.white70),
                  ),
                ),
              )
            else
              ...c.logList.map(
                (log) => log['type'] == 'session'
                    ? _buildSessionCard(context, c, log)
                    : _buildManualCard(context, c, log),
              ),
          ],
        );
      }),
    );
  }

  Widget _buildStatsHeader(WorkoutProgress p) {
    return Card(
      color: const Color(0xFF2C2C2E),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
        child: Wrap(
          alignment: WrapAlignment.spaceAround,
          spacing: 16,
          runSpacing: 12,
          children: [
            _metricItem('${p.completedSessions}', 'Selesai'),
            Container(width: 1, height: 36, color: Colors.white12),
            _metricItem('${p.sessionsThisWeek}', 'Minggu Ini'),
            Container(width: 1, height: 36, color: Colors.white12),
            _metricItem('${p.loggedExercises}', 'Exercises'),
          ],
        ),
      ),
    );
  }

  Widget _metricItem(String number, String label) {
    return Column(
      children: [
        Text(
          number,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: Color(0xFF00F0FF),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
      ],
    );
  }

  Widget _buildSessionCard(
    BuildContext context,
    WorkoutLogController c,
    Map<String, dynamic> log,
  ) {
    final status = log['status']?.toString();
    final info = _resolveStatus(status);

    // Only completed sessions can be tapped to show detail
    final isCompleted =
        status == null || status.isEmpty || status == 'completed';

    WorkoutSession? session;
    if (isCompleted) {
      try {
        session = WorkoutSession.fromMap(log['id'] as String, log);
      } catch (_) {
        // malformed — show as a simple card
      }
    }

    final title = log['schedule_name']?.toString() ?? 'Workout Session';
    final dateStr = _formatDate(
      log['completed_at'] ?? log['end_time'] ?? log['created_at'],
    );

    return Card(
      color: const Color(0xFF2C2C2E),
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        onTap: (isCompleted && session != null)
            ? () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => WorkoutSessionDetailPage(session: session!),
                ),
              )
            : null,
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: info.color.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(info.icon, color: info.color),
        ),
        title: Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            // Status badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: info.color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: info.color.withValues(alpha: 0.5)),
              ),
              child: Text(
                info.label,
                style: TextStyle(
                  color: info.color,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              dateStr,
              style: const TextStyle(color: Colors.white54, fontSize: 12),
            ),
            if (isCompleted && session != null)
              Text(
                '${formatWorkoutDuration(session.duration)} • ${session.exercises.length} Latihan • ${session.totalSets} Sets',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
          ],
        ),
        trailing: log['id'].toString().startsWith('occurrence_')
            ? null
            : IconButton(
                icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                tooltip: 'Hapus riwayat',
                onPressed: () => _confirmDelete(
                  context,
                  'Hapus Sesi Latihan?',
                  'Yakin ingin menghapus riwayat sesi "$title"?',
                  () => c.deleteLog(log['id'] as String),
                ),
              ),
      ),
    );
  }

  Widget _buildManualCard(
    BuildContext context,
    WorkoutLogController c,
    Map<String, dynamic> log,
  ) {
    return Card(
      color: const Color(0xFF2C2C2E),
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xFF00F0FF).withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(Icons.fitness_center, color: Color(0xFF00F0FF)),
        ),
        title: Text(
          '${log['exercise_name']}',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
        subtitle: Text(
          '${log['sets']} Sets × ${log['reps']} Reps • ${log['weight_kg'] ?? 0} kg',
          style: const TextStyle(color: Colors.white70, fontSize: 13),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.edit_outlined, color: Colors.orangeAccent),
              tooltip: 'Edit log',
              onPressed: () => _showManualLogDialog(context, c, log: log),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
              tooltip: 'Hapus log',
              onPressed: () => _confirmDelete(
                context,
                'Hapus Latihan?',
                'Yakin ingin menghapus riwayat "${log['exercise_name']}"?',
                () => c.deleteLog(log['id'] as String),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(dynamic value) {
    DateTime? d;
    if (value is DateTime) {
      d = value;
    } else if (value is String) {
      d = DateTime.tryParse(value);
    }
    if (d != null) {
      return '${d.day}/${d.month}/${d.year} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    }
    return '';
  }

  Future<void> _confirmDelete(
    BuildContext context,
    String title,
    String content,
    VoidCallback onConfirmed,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF2C2C2E),
        title: Text(title, style: const TextStyle(color: Colors.white)),
        content: Text(content, style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal', style: TextStyle(color: Colors.white70)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Hapus',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      onConfirmed();
    }
  }

  void _showManualLogDialog(
    BuildContext context,
    WorkoutLogController c, {
    Map<String, dynamic>? log,
  }) {
    final isEdit = log != null;
    if (isEdit) {
      c.exerciseNameC.text = log['exercise_name']?.toString() ?? '';
      c.setsC.text = log['sets']?.toString() ?? '';
      c.repsC.text = log['reps']?.toString() ?? '';
      c.weightC.text = log['weight_kg']?.toString() ?? '';
    } else {
      c.exerciseNameC.clear();
      c.setsC.clear();
      c.repsC.clear();
      c.weightC.clear();
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1C1C1E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          20 + MediaQuery.of(ctx).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isEdit ? 'Edit Latihan' : 'Manual Log',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: c.exerciseNameC,
              readOnly: true,
              onTap: () async {
                final exercise = await Navigator.push<ExerciseModel>(
                  ctx,
                  MaterialPageRoute(
                    builder: (_) => const CatalogPage(pick: true),
                  ),
                );
                if (exercise != null) c.exerciseNameC.text = exercise.name;
              },
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                labelText: 'Exercise Name',
                labelStyle: const TextStyle(color: Colors.white70),
                filled: true,
                fillColor: const Color(0xFF2C2C2E),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _inputField(c.setsC, 'Sets')),
                const SizedBox(width: 8),
                Expanded(child: _inputField(c.repsC, 'Reps')),
                const SizedBox(width: 8),
                Expanded(child: _inputField(c.weightC, 'Weight (kg)')),
              ],
            ),
            const SizedBox(height: 16),
            Obx(
              () => ElevatedButton(
                onPressed: c.isLoading.value
                    ? null
                    : () {
                        if (isEdit) {
                          c.updateLog(log['id'] as String);
                        } else {
                          c.addLog();
                        }
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF00F0FF),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Text(
                  c.isLoading.value
                      ? 'Saving...'
                      : (isEdit ? 'Update' : 'Save'),
                  style: const TextStyle(
                    color: Colors.black,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      isScrollControlled: true,
    );
  }

  Widget _inputField(TextEditingController ctrl, String hint) {
    return TextField(
      controller: ctrl,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        labelText: hint,
        labelStyle: const TextStyle(color: Colors.white70),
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
}
