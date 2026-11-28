import 'dart:async';
import 'package:flutter/foundation.dart';
import '../model/schedule.dart';
import '../service/schedule_repository.dart';
import '../service/notification_service.dart';

class ScheduleController extends ChangeNotifier {
  final ScheduleRepository repository;
  final Duration timeout;
  final WorkoutReminders reminders;
  String reminderWarning = '';

  ScheduleController({
    ScheduleRepository? repository,
    WorkoutReminders? reminders,
    this.timeout = const Duration(seconds: 15),
  }) : repository = repository ?? LocalScheduleRepository(),
       reminders = reminders ?? NotificationService.instance;

  List<WorkoutSchedule> schedules = [];
  bool loading = false, saving = false;
  String error = '';
  bool _bound = false;
  int _generation = 0;
  StreamSubscription<List<WorkoutSchedule>>? _subscription;
  Timer? _readTimer;
  bool _disposed = false;

  bool get isBound => _bound;

  void load() {
    if (_disposed || _bound) return;
    _generation++;
    _subscription?.cancel();
    _subscription = null;
    _readTimer?.cancel();
    _bound = true;
    schedules = [];
    error = '';
    loading = true;
    notifyListeners();

    final generation = _generation;
    _readTimer = Timer(timeout, () {
      if (_disposed || generation != _generation) return;
      loading = false;
      error = 'Waktu memuat jadwal habis. Coba lagi.';
      notifyListeners();
      _subscription?.cancel();
    });

    _subscription = repository.watch().listen(
      (items) {
        _readTimer?.cancel();
        if (_disposed || generation != _generation) return;
        schedules = items;
        loading = false;
        error = '';
        notifyListeners();
      },
      onError: (Object e) {
        _readTimer?.cancel();
        if (_disposed || generation != _generation) return;
        loading = false;
        error = 'Gagal memuat jadwal. Silakan coba lagi.';
        notifyListeners();
      },
    );
  }

  void retry() {
    _bound = false;
    load();
  }

  String newId() {
    if (_disposed || !_bound) throw StateError('Jadwal belum dimuat');
    return repository.newId();
  }

  Future<bool> save(WorkoutSchedule schedule) =>
      _write(() => repository.save(schedule), () => reminders.sync(schedule));

  Future<bool> delete(String id) => _write(
    () => repository.delete(id),
    () => reminders.cancelWorkoutReminders(id),
    deleting: true,
  );

  Future<bool> _write(
    Future<void> Function() operation,
    Future<void> Function() notify, {
    bool deleting = false,
  }) async {
    if (_disposed || saving) return false;
    final generation = _generation;
    saving = true;
    error = '';
    reminderWarning = '';
    notifyListeners();
    try {
      await operation();
      try {
        await notify();
      } catch (_) {
        reminderWarning = deleting
            ? 'Jadwal dihapus. Pengingat lama gagal dibatalkan; buka ulang aplikasi untuk mencoba pembatalan kembali.'
            : 'Data jadwal tersimpan. Pengingat gagal diperbarui; periksa izin notifikasi dan coba simpan ulang.';
      }
      if (_disposed || generation != _generation) return false;
      return true;
    } on TimeoutException {
      if (!_disposed && generation == _generation) {
        error =
            'Waktu habis; hasil penyimpanan belum dapat dipastikan. Periksa jadwal sebelum mencoba ID yang sama lagi.';
      }
      return false;
    } catch (_) {
      if (!_disposed && generation == _generation) {
        error = 'Gagal menyimpan jadwal. Silakan coba lagi.';
      }
      return false;
    } finally {
      saving = false;
      if (!_disposed && generation == _generation) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _readTimer?.cancel();
    _subscription?.cancel();
    super.dispose();
  }
}
