import 'package:get/get.dart';
import 'package:aplikasi_gym/model/exercise_model.dart';
import 'package:aplikasi_gym/service/api_service.dart';

class ExerciseController extends GetxController {
  ExerciseController({ApiService? apiService})
    : _api = apiService ?? ApiService();

  final ApiService _api;
  final isLoading = false.obs;
  final isLoadingMore = false.obs;
  final hasNextPage = false.obs;
  final totalCount = 0.obs;
  final exerciseList = <ExerciseModel>[].obs;
  final filteredList = <ExerciseModel>[].obs;
  final errorMessage = ''.obs;

  String _category = 'chest';
  String _query = '';
  String _muscleFilter = '';
  String? _nextCursor;
  int _requestId = 0;
  bool _disposed = false;

  String get query => _query;
  String get selectedMuscle =>
      _muscleFilter.isNotEmpty ? _muscleFilter : _mapMuscleName(_category);

  Future<void> fetchExercises(String categoryUI) async {
    if (_disposed) return;
    final nextCategory = categoryUI.toLowerCase();
    if (nextCategory != _category) {
      _query = '';
      _muscleFilter = '';
    }
    _category = nextCategory;
    final requestId = ++_requestId;
    isLoading.value = true;
    errorMessage.value = '';
    exerciseList.clear();
    filteredList.clear();
    try {
      final muscle = _mapMuscleName(_category);
      final data = await _api.fetchExercises(muscle);
      if (requestId != _requestId) return;
      exerciseList.assignAll(data);
      _applyFilters();
    } on ExerciseApiException catch (error) {
      if (requestId == _requestId) errorMessage.value = error.message;
    } catch (_) {
      if (requestId == _requestId) {
        errorMessage.value = 'Terjadi kesalahan saat memuat latihan.';
      }
    } finally {
      if (requestId == _requestId) isLoading.value = false;
    }
  }

  Future<void> loadMore() async {
    if (_disposed ||
        isLoadingMore.value ||
        !hasNextPage.value ||
        _nextCursor == null) {
      return;
    }
    isLoadingMore.value = true;
    final requestId = _requestId;
    try {
      final res = await _api.fetchExercisesPage(
        category: _category,
        cursor: _nextCursor,
        limit: 25,
      );
      if (requestId != _requestId) return;
      final existingNames = exerciseList
          .map((e) => e.name.toLowerCase())
          .toSet();
      final newItems = res.exercises
          .where((e) => !existingNames.contains(e.name.toLowerCase()))
          .toList();
      exerciseList.addAll(newItems);
      _nextCursor = res.nextCursor;
      hasNextPage.value = res.hasNextPage;
      _applyFilters();
    } catch (_) {
    } finally {
      if (requestId == _requestId) isLoadingMore.value = false;
    }
  }

  void runFilter(String keyword) {
    _query = keyword.trim().toLowerCase();
    _applyFilters();
  }

  Future<void> setMuscleFilter(String muscle) async {
    final normalized = _mapMuscleName(muscle.toLowerCase());
    _query = '';
    _muscleFilter = normalized;
    if (normalized != _mapMuscleName(_category)) {
      _category = normalized;
      await fetchExercises(normalized);
      return;
    }
    _applyFilters();
  }

  void _applyFilters() {
    filteredList.assignAll(
      exerciseList.where(
        (item) =>
            item.name.toLowerCase().contains(_query) &&
            (_muscleFilter.isEmpty ||
                item.muscle.toLowerCase() == _muscleFilter),
      ),
    );
  }

  String _mapMuscleName(String category) {
    switch (category) {
      case 'chest':
      case 'biceps':
      case 'triceps':
      case 'abdominals':
      case 'lats':
      case 'calves':
      case 'shoulders':
      case 'quadriceps':
      case 'traps':
      case 'middle_back':
        return category;
      case 'back':
        return 'middle_back';
      case 'legs':
        return 'quadriceps';
      default:
        return category;
    }
  }

  String getImageAsset(String muscle) {
    switch (muscle.toLowerCase()) {
      case 'chest':
        return 'assets/images/chest.png';
      case 'back':
      case 'lats':
      case 'middle_back':
        return 'assets/images/back.png';
      case 'biceps':
        return 'assets/images/biceps.png';
      case 'triceps':
        return 'assets/images/triceps.png';
      case 'legs':
      case 'quadriceps':
      case 'calves':
        return 'assets/images/legs.jpg';
      case 'abdominals':
        return 'assets/images/abs.jpg';
      case 'shoulders':
      case 'traps':
        return 'assets/images/shoulders.png';
      default:
        return 'assets/images/gym_logo.png';
    }
  }

  @override
  void onClose() {
    _disposed = true;
    ++_requestId;
    isLoading.value = false;
    isLoadingMore.value = false;
    _api.close();
    super.onClose();
  }
}
