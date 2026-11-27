import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'controller/workout_log_controller.dart';
import 'controller/schedule_controller.dart';
import 'service/schedule_repository.dart';
import 'view/schedule/schedule_editor_page.dart';
import 'package:aplikasi_gym/service/notification_service.dart';
import 'package:aplikasi_gym/view/home/home_page.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize local notifications & timezone
  try {
    final notifications = NotificationService.instance;
    await notifications.initialize();
    if (notifications.supported) {
      final schedules = await LocalScheduleRepository().watch().first;
      for (final schedule in schedules) {
        try {
          await notifications.sync(schedule, requestPermission: false);
        } catch (e) {
          debugPrint('Pengingat ${schedule.id} belum tersinkron: $e');
        }
      }
    }
  } catch (e) {
    debugPrint('Pengingat belum tersedia: $e');
  }

  Get.put(WorkoutLogController(), permanent: true);

  NotificationService.instance.onScheduleTap = _openSchedule;
  runApp(const MyApp());
  WidgetsBinding.instance.addPostFrameCallback((_) {
    final id = NotificationService.instance.launchScheduleId;
    if (id != null) _openSchedule(id);
  });
}

Future<void> _openSchedule(String id) async {
  final controller = ScheduleController()..load();
  try {
    final schedules = await controller.repository.watch().first;
    final matches = schedules.where((s) => s.id == id);
    if (matches.isEmpty) {
      Get.snackbar('Jadwal tidak ditemukan', 'Jadwal mungkin sudah dihapus.');
      return;
    }
    await Get.to(
      () => ScheduleEditorPage(controller: controller, existing: matches.first),
    );
  } catch (_) {
    Get.snackbar('Jadwal belum tersedia', 'Buka daftar jadwal dan coba lagi.');
  } finally {
    controller.dispose();
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Get Fit Gym',
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF1C1C1E),
        primaryColor: const Color(0xFF00F0FF),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF00F0FF),
          secondary: Color(0xFF00F0FF),
        ),
      ),
      home: const HomePage(),
    );
  }
}
