import 'package:flutter/material.dart';
import '../../model/workout_session.dart';

class WorkoutSessionDetailPage extends StatelessWidget {
  final WorkoutSession session;

  const WorkoutSessionDetailPage({super.key, required this.session});

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF1C1C1E),
        colorScheme: const ColorScheme.dark(primary: Color(0xFF00F0FF)),
      ),
      child: Scaffold(
        appBar: AppBar(
          title: Text(session.name),
          backgroundColor: const Color(0xFF1C1C1E),
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF2C2C2E),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    session.name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Duration: ${formatWorkoutDuration(session.duration)}',
                    style: const TextStyle(
                      color: Color(0xFF00F0FF),
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${session.exercises.length} Exercises • ${session.totalSets} Sets • ${session.totalReps} Total Reps',
                    style: const TextStyle(color: Colors.white70),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Exercise Breakdown',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            ...session.exercises.map(
              (e) => Card(
                color: const Color(0xFF2C2C2E),
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        e.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Target: ${e.targetSets} × ${e.targetReps}${e.targetWeight == null ? '' : ' • ${e.targetWeight} kg'}',
                        style: const TextStyle(color: Colors.white60),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Actual: ${e.actualSets} × ${e.actualReps}${e.actualWeight == null ? '' : ' • ${e.actualWeight} kg'}',
                        style: const TextStyle(
                          color: Color(0xFF00F0FF),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (e.notes.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Notes: ${e.notes}',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
