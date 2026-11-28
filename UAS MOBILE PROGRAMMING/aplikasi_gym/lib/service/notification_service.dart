import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as data;
import 'package:timezone/timezone.dart' as tz;
import '../model/schedule.dart';

abstract class WorkoutReminders {
  Future<void> sync(WorkoutSchedule schedule, {bool requestPermission = true});
  Future<void> cancelWorkoutReminders(String scheduleId);
}

class NotificationService implements WorkoutReminders {
  NotificationService._();
  @visibleForTesting
  NotificationService.forTesting({
    required Future<String?> Function() timezoneName,
  }) : _timezoneName = timezoneName;
  static final instance = NotificationService._();
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<String?> Function()? _timezoneName;
  Future<void>? _initializing;
  Future<void> _tail = Future<void>.value();
  void Function(String)? onScheduleTap;
  String? launchScheduleId;
  bool get supported =>
      !kIsWeb && (Platform.isAndroid || _timezoneName != null);
  static const _channelId = 'getfit_workout_reminders';
  static const _channelName = 'Pengingat Jadwal Latihan';
  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: 'Notifikasi pengingat jadwal workout',
      importance: Importance.high,
      priority: Priority.high,
      icon: 'ic_stat_workout',
    ),
  );
  Future<void> _serial(Future<void> Function() action) {
    final result = _tail.then((_) => action());
    _tail = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  Future<void> initialize() async {
    if (!supported) return;
    try {
      await (_initializing ??= _initialize());
    } catch (_) {
      _initializing = null;
      rethrow;
    }
  }

  Future<void> _zone() async {
    final zone =
        await (_timezoneName?.call() ??
            const MethodChannel(
              'getfit/device_timezone',
            ).invokeMethod<String>('getTimeZone'));
    if (zone == null) throw StateError('Zona waktu perangkat tidak tersedia');
    tz.setLocalLocation(tz.getLocation(zone));
  }

  Future<void> _initialize() async {
    data.initializeTimeZones();
    await _zone();
    await _plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_workout'),
      ),
      onDidReceiveNotificationResponse: (r) {
        final id = _payloadId(r.payload);
        if (id != null) onScheduleTap?.call(id);
      },
    );
    await _android!.createNotificationChannel(
      const AndroidNotificationChannel(
        _channelId,
        _channelName,
        description: 'Notifikasi pengingat jadwal workout',
        importance: Importance.high,
      ),
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp == true) {
      launchScheduleId = _payloadId(launch?.notificationResponse?.payload);
    }
  }

  static String? _payloadId(String? p) =>
      p != null && p.startsWith('schedule:') ? p.substring(9) : null;
  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();
  Future<bool> requestPermission() async {
    if (!supported) return false;
    await initialize();
    return await _android!.requestNotificationsPermission() ?? false;
  }

  @override
  Future<void> sync(WorkoutSchedule s, {bool requestPermission = true}) {
    if (!supported) {
      return s.reminderEnabled
          ? Future.error(
              UnsupportedError('Pengingat hanya tersedia di Android'),
            )
          : Future.value();
    }
    return _serial(() => _sync(s, requestPermission: requestPermission));
  }

  Future<void> _sync(
    WorkoutSchedule s, {
    required bool requestPermission,
  }) async {
    await initialize();
    await _cancel(s.id);
    if (!s.reminderEnabled || s.workoutMinutes == null) return;
    final allowed = requestPermission
        ? await this.requestPermission()
        : await _android!.areNotificationsEnabled() ?? false;
    if (!allowed) throw StateError('Izin notifikasi belum diberikan');
    await _zone();
    try {
      for (final day in s.weekdays) {
        await _plugin.zonedSchedule(
          notificationId(s.id, day),
          'GetFitGym — Waktunya Latihan!',
          '${s.name} • Jam ${(s.workoutMinutes! ~/ 60).toString().padLeft(2, "0")}:${(s.workoutMinutes! % 60).toString().padLeft(2, "0")} • ${s.reminderMinutes == 0 ? "Mulai sekarang" : "${s.reminderMinutes} menit lagi"}',
          nextReminder(
            tz.TZDateTime.now(tz.local),
            day,
            s.workoutMinutes!,
            s.reminderMinutes,
          ),
          _details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
          payload: 'schedule:${s.id}',
        );
      }
    } catch (_) {
      await _cancel(s.id);
      rethrow;
    }
  }

  /// Rebuild persisted schedules and remove orphan alarms after a failed delete.
  /// Keep the whole reconciliation in the same queue as edits and deletes.
  Future<void> reconcile(List<WorkoutSchedule> schedules) {
    if (!supported) return Future.value();
    return _serial(() async {
      await initialize();
      final ids = schedules.map((s) => s.id).toSet();
      Object? failure;
      for (final pending in await _plugin.pendingNotificationRequests()) {
        final id = _payloadId(pending.payload);
        if (id != null && !ids.contains(id)) {
          try {
            await _plugin.cancel(pending.id);
          } catch (e) {
            failure = e;
          }
        }
      }
      for (final schedule in schedules) {
        try {
          await _sync(schedule, requestPermission: false);
        } catch (e) {
          failure = e;
        }
      }
      if (failure != null) throw failure;
    });
  }

  Future<void> _cancel(String id) async {
    // Compatible IDs clear the previous release's legacy 07:00 alarms too.
    for (var day = 1; day <= 7; day++) {
      await _plugin.cancel(notificationId(id, day));
    }
  }

  @override
  Future<void> cancelWorkoutReminders(String id) => !supported
      ? Future.value()
      : _serial(() async {
          if (!supported) return;
          await initialize();
          await _cancel(id);
        });
  Future<void> showImmediateNotification({
    String title = 'Tes pengingat latihan',
    String body = 'Notifikasi Get Fit Gym',
    int id = 0,
  }) => _serial(() async {
    if (!await requestPermission()) {
      throw StateError(
        'Izin notifikasi belum diberikan atau perangkat tidak didukung',
      );
    }
    await _plugin.show(id, title, body, _details);
  });
  static int notificationId(String id, int weekday) {
    var hash = 2166136261;
    for (final unit in id.codeUnits) {
      hash = ((hash ^ unit) * 16777619) & 0x7fffffff;
    }
    return (hash % 200000000) * 10 + weekday;
  }

  static tz.TZDateTime nextReminder(
    tz.TZDateTime now,
    int weekday,
    int workoutMinutes,
    int lead,
  ) {
    final offset = (weekday - now.weekday + 7) % 7;
    var workout = tz.TZDateTime(
      now.location,
      now.year,
      now.month,
      now.day + offset,
      workoutMinutes ~/ 60,
      workoutMinutes % 60,
    );
    var reminder = workout.subtract(Duration(minutes: lead));
    if (!reminder.isAfter(now)) {
      workout = tz.TZDateTime(
        now.location,
        now.year,
        now.month,
        now.day + offset + 7,
        workoutMinutes ~/ 60,
        workoutMinutes % 60,
      );
      reminder = workout.subtract(Duration(minutes: lead));
    }
    return reminder;
  }
}
