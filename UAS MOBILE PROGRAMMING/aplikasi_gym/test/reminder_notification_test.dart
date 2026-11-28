import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:aplikasi_gym/model/schedule.dart';
import 'package:timezone/data/latest.dart' as data;
import 'package:timezone/timezone.dart' as tz;
import 'package:aplikasi_gym/service/notification_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(data.initializeTimeZones);
  test(
    'serialized sync cancels first, initializes once, schedules inexact with payload and offset',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('dexterous.com/flutter/local_notifications'),
            (call) async {
              calls.add(call);
              if (call.method == 'requestNotificationsPermission' ||
                  call.method == 'areNotificationsEnabled' ||
                  call.method == 'initialize') {
                return true;
              }
              if (call.method == 'getNotificationAppLaunchDetails') {
                return <String, dynamic>{'notificationLaunchedApp': false};
              }
              return null;
            },
          );
      final service = NotificationService.forTesting(
        timezoneName: () async => 'Asia/Jakarta',
      );
      final s = WorkoutSchedule(
        id: 's',
        name: 'Gym',
        weekdays: [1],
        exercises: [
          const ScheduleExercise(
            name: 'Row',
            muscle: '',
            equipment: '',
            sets: 3,
            reps: 10,
          ),
        ],
        workoutMinutes: 15,
        reminderMinutes: 30,
        reminderEnabled: true,
      );
      await Future.wait([service.sync(s), service.cancelWorkoutReminders('s')]);
      expect(calls.where((c) => c.method == 'initialize').length, 1);
      final schedule = calls.singleWhere((c) => c.method == 'zonedSchedule');
      expect(schedule.arguments['payload'], 'schedule:s');
      expect(schedule.arguments['title'], 'GetFitGym — Waktunya Latihan!');
      expect(schedule.arguments['body'], 'Gym • Jam 00:15 • 30 menit lagi');
      expect(schedule.arguments['scheduledDateTime'], contains('23:45:00'));
      expect(
        calls.indexOf(schedule),
        greaterThan(calls.indexWhere((c) => c.method == 'cancel')),
      );
      expect(calls.last.method, 'cancel');
      expect(
        schedule.arguments['platformSpecifics']['scheduleMode'],
        'inexactAllowWhileIdle',
      );
      calls.clear();
      final disabled = WorkoutSchedule(
        id: 's',
        name: 'Gym',
        weekdays: [1],
        exercises: s.exercises,
      );
      await service.sync(disabled, requestPermission: false);
      expect(calls.where((c) => c.method == 'cancel').length, 7);
      expect(
        calls.where((c) => c.method == 'requestNotificationsPermission'),
        isEmpty,
      );
      expect(calls.where((c) => c.method == 'zonedSchedule'), isEmpty);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('dexterous.com/flutter/local_notifications'),
            (call) async {
              calls.add(call);
              if (call.method == 'pendingNotificationRequests') {
                return [
                  {
                    'id': 91,
                    'title': '',
                    'body': '',
                    'payload': 'schedule:deleted',
                  },
                  {'id': 92, 'title': '', 'body': '', 'payload': 'unrelated'},
                ];
              }
              return false;
            },
          );
      calls.clear();
      await expectLater(service.sync(s), throwsStateError);
      expect(calls.first.method, 'cancel');
      expect(calls.where((c) => c.method == 'zonedSchedule'), isEmpty);
      calls.clear();
      await service.reconcile([]);
      expect(
        calls.where((c) => c.method == 'cancel').map((c) => c.arguments['id']),
        [91],
      );
      expect(
        calls.where((c) => c.method == 'requestNotificationsPermission'),
        isEmpty,
      );
      calls.clear();
      // A denied enabled schedule must not prevent cleanup of disabled ones.
      await expectLater(service.reconcile([s, disabled]), throwsStateError);
      expect(calls.where((c) => c.method == 'cancel').length, 15);
      expect(
        calls.where((c) => c.method == 'requestNotificationsPermission'),
        isEmpty,
      );
      expect(calls.where((c) => c.method == 'zonedSchedule'), isEmpty);
      await expectLater(service.showImmediateNotification(), throwsStateError);
      expect(calls.where((c) => c.method == 'show'), isEmpty);
    },
  );
  test(
    'Monday midnight reminder crosses to Sunday and advances after due time',
    () {
      final zone = tz.getLocation('Asia/Jakarta');
      final now = tz.TZDateTime(zone, 2026, 11, 29, 22);
      expect(
        NotificationService.nextReminder(now, 1, 15, 30),
        tz.TZDateTime(zone, 2026, 11, 29, 23, 45),
      );
      expect(
        NotificationService.nextReminder(
          tz.TZDateTime(zone, 2026, 11, 29, 23, 45),
          1,
          15,
          30,
        ),
        tz.TZDateTime(zone, 2026, 12, 6, 23, 45),
      );
    },
  );
  test('weekly advance preserves local workout time across DST', () {
    final zone = tz.getLocation('America/New_York');
    // Seven calendar days, not a 168-hour addition across spring forward.
    expect(
      NotificationService.nextReminder(
        tz.TZDateTime(zone, 2026, 3, 1, 9),
        7,
        480,
        30,
      ),
      tz.TZDateTime(zone, 2026, 3, 8, 7, 30),
    );
    expect(
      NotificationService.nextReminder(
        tz.TZDateTime(zone, 2026, 10, 25, 9),
        7,
        480,
        30,
      ),
      tz.TZDateTime(zone, 2026, 11, 1, 7, 30),
    );
  });
  test('ids use full schedule id and weekday and remain stable', () {
    final ids = <int>{};
    for (final id in ['sched_123_a', 'sched_123_b']) {
      for (var d = 1; d <= 7; d++) {
        ids.add(NotificationService.notificationId(id, d));
      }
    }
    expect(ids.length, 14);
    expect(
      NotificationService.notificationId('sched_123_a', 1),
      NotificationService.notificationId('sched_123_a', 1),
    );
  });
}
