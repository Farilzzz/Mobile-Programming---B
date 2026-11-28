import 'package:flutter/material.dart';
import '../../controller/schedule_controller.dart';
import '../../service/schedule_repository.dart';
import 'today_schedule_widget.dart';

class ScheduleHomeSection extends StatefulWidget {
  const ScheduleHomeSection({super.key});
  @override
  State<ScheduleHomeSection> createState() => _ScheduleHomeSectionState();
}

class _ScheduleHomeSectionState extends State<ScheduleHomeSection> {
  late final ScheduleController controller;

  @override
  void initState() {
    super.initState();
    controller = ScheduleController(repository: LocalScheduleRepository());
    controller.load();
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      TodayScheduleWidget(controller: controller);
}
