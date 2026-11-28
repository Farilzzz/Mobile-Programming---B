import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:aplikasi_gym/model/workout_log_input.dart';
import '../model/workout_session.dart';
import '../model/workout_session_draft.dart';
import '../service/workout_log_repository.dart';

class WorkoutLogController extends GetxController {
  final WorkoutLogRepository repository;
  final Duration timeout;

  WorkoutLogController({
    WorkoutLogRepository? repository,
    this.timeout = const Duration(seconds: 15),
  }) : repository = repository ?? LocalWorkoutLogRepository();

  int _generation = 0;
  String? _pendingSessionId;
  final error = ''.obs;

  var isLoading = false.obs;
  var logList = <Map<String, dynamic>>[].obs;
  StreamSubscription<List<Map<String, dynamic>>>? _logsSubscription;

  final exerciseNameC = TextEditingController();
  final weightC = TextEditingController();
  final repsC = TextEditingController();
  final setsC = TextEditingController();

  @override
  void onInit() {
    super.onInit();
    fetchLogs();
  }

  void fetchLogs() {
    final generation = ++_generation;
    _logsSubscription?.cancel();
    logList.clear();
    _pendingSessionId = null;

    _logsSubscription = repository.watchLogs().listen(
      (logs) {
        if (generation != _generation) return;
        logList.assignAll(logs);
      },
      onError: (Object e) {
        if (generation == _generation) {
          error.value = 'Gagal memuat History. Silakan coba lagi.';
        }
      },
    );
  }

  Future<Map<String, dynamic>?> getActiveSession() async {
    try {
      error.value = '';
      return await repository.getActiveSession().timeout(timeout);
    } catch (_) {
      error.value = 'Gagal memuat draft. Silakan coba lagi.';
      return null;
    }
  }

  Future<bool> saveDraft(WorkoutSessionDraft draft) async {
    if (isLoading.value) {
      return false;
    }
    final generation = _generation;
    isLoading.value = true;
    error.value = '';

    try {
      await repository
          .saveDraft(draft.sessionId, draft.toMap())
          .timeout(timeout);
      if (generation != _generation) return false;
      return true;
    } on TimeoutException {
      if (generation == _generation) {
        error.value = 'Waktu penyimpanan draft habis.';
      }
      return false;
    } catch (_) {
      if (generation == _generation) {
        error.value = 'Gagal menyimpan draft.';
      }
      return false;
    } finally {
      if (generation == _generation) isLoading.value = false;
    }
  }

  Future<bool> saveWorkoutSession(
    WorkoutSession session, {
    String? stableId,
  }) async {
    if (isLoading.value) {
      return false;
    }

    final effectiveId =
        stableId ?? (session.id.isNotEmpty ? session.id : repository.newId());

    if (_pendingSessionId == effectiveId) {
      return false; // Prevent double submit
    }
    _pendingSessionId = effectiveId;

    final generation = _generation;
    isLoading.value = true;
    error.value = '';

    try {
      await repository
          .saveSession(effectiveId, session.toMap())
          .timeout(timeout);
      if (generation != _generation) return false;
      _pendingSessionId = null;
      return true;
    } on TimeoutException {
      if (generation == _generation) {
        error.value = 'Waktu penyimpanan sesi habis.';
      }
      _pendingSessionId = null;
      return false;
    } catch (_) {
      if (generation == _generation) {
        error.value = 'Gagal menyimpan sesi latihan.';
      }
      _pendingSessionId = null;
      return false;
    } finally {
      if (generation == _generation) isLoading.value = false;
    }
  }

  /// Alias for saveWorkoutSession used across widget tests and views
  Future<bool> saveSession(WorkoutSession session, {String? stableId}) =>
      saveWorkoutSession(session, stableId: stableId);

  Future<void> discardSession(String sessionId) async {
    final draft = await repository.getActiveSession();
    if (draft == null || draft['id'] != sessionId) return;
    await repository.saveSession(sessionId, {
      ...draft,
      'status': 'cancelled',
      'end_time': DateTime.now().toIso8601String(),
    });
  }

  Future<void> addLog({String? forcedName}) async {
    if (isLoading.value) return;

    WorkoutLogInput input;
    try {
      input = WorkoutLogInput.parse(
        exerciseName: forcedName ?? exerciseNameC.text,
        setsText: setsC.text,
        repsText: repsC.text,
        weightText: weightC.text,
      );
    } on FormatException catch (e) {
      Get.snackbar(
        "Input Tidak Valid",
        e.message,
        backgroundColor: Colors.redAccent,
        colorText: Colors.white,
      );
      return;
    }

    try {
      isLoading(true);

      await repository.addSingleLog(input.toMap()).timeout(timeout);

      _clearForm();
      if (Get.isBottomSheetOpen == true) {
        Get.back();
      }

      Get.snackbar(
        "Berhasil",
        "Latihan berhasil dicatat!",
        backgroundColor: Colors.green,
        colorText: Colors.white,
      );
    } on TimeoutException {
      Get.snackbar(
        "Waktu Habis",
        "Waktu operasi habis. Periksa History latihan Anda.",
      );
    } catch (e) {
      Get.snackbar(
        "Error",
        "Gagal menyimpan latihan: $e",
        backgroundColor: Colors.redAccent,
        colorText: Colors.white,
      );
    } finally {
      isLoading(false);
    }
  }

  Future<void> updateLog(String logId) async {
    if (isLoading.value) return;

    WorkoutLogInput input;
    try {
      input = WorkoutLogInput.parse(
        exerciseName: exerciseNameC.text,
        setsText: setsC.text,
        repsText: repsC.text,
        weightText: weightC.text,
      );
    } on FormatException catch (e) {
      Get.snackbar(
        "Input Tidak Valid",
        e.message,
        backgroundColor: Colors.redAccent,
        colorText: Colors.white,
      );
      return;
    }

    try {
      isLoading(true);

      await repository.updateSingleLog(logId, input.toMap()).timeout(timeout);

      if (Get.isBottomSheetOpen == true) {
        Get.back();
      }
      _clearForm();
      Get.snackbar("Berhasil", "Catatan latihan diperbarui!");
    } on TimeoutException {
      Get.snackbar("Waktu Habis", "Operasi melebihi batas waktu.");
    } catch (e) {
      Get.snackbar(
        "Error",
        "Gagal memperbarui: $e",
        backgroundColor: Colors.redAccent,
        colorText: Colors.white,
      );
    } finally {
      isLoading(false);
    }
  }

  Future<void> deleteLog(String logId) async {
    if (isLoading.value) return;

    try {
      isLoading(true);
      await repository.deleteLog(logId).timeout(timeout);
      Get.snackbar("Dihapus", "Catatan latihan telah dihapus");
    } catch (e) {
      Get.snackbar("Error", "Gagal menghapus: $e");
    } finally {
      isLoading(false);
    }
  }

  void _clearForm() {
    exerciseNameC.clear();
    weightC.clear();
    repsC.clear();
    setsC.clear();
  }

  @override
  void onClose() {
    _generation++;
    _logsSubscription?.cancel();
    exerciseNameC.dispose();
    weightC.dispose();
    repsC.dispose();
    setsC.dispose();
    super.onClose();
  }
}
