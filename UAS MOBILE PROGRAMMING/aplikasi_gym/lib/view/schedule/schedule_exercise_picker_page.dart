import 'package:flutter/material.dart';
import '../workout/catalog_page.dart';

/// Redirects to CatalogPage in pick mode so users can pick any API exercise.
class ScheduleExercisePickerPage extends StatelessWidget {
  const ScheduleExercisePickerPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const CatalogPage(pick: true);
  }
}
