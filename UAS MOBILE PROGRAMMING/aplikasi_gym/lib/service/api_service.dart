import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:aplikasi_gym/model/exercise_model.dart';

class ExerciseApiException implements Exception {
  final String message;
  final int? statusCode;

  const ExerciseApiException(this.message, {this.statusCode});

  @override
  String toString() =>
      'ExerciseApiException: $message${statusCode != null ? ' (Status: $statusCode)' : ''}';
}

class ExerciseApiResponse {
  final List<ExerciseModel> exercises;
  final int total;
  final bool hasNextPage;
  final String? nextCursor;

  const ExerciseApiResponse({
    required this.exercises,
    required this.total,
    required this.hasNextPage,
    this.nextCursor,
  });
}

class ApiService {
  static const String baseUrl = 'https://oss.exercisedb.dev/api/v1';
  final Duration timeout;
  final String? apiKey;
  final http.Client _client;

  ApiService({
    this.apiKey,
    http.Client? client,
    this.timeout = const Duration(seconds: 15),
  }) : _client = client ?? http.Client();

  void close() => _client.close();

  static Map<String, String>? _resolveFilter(String categoryOrMuscle) {
    final lower = categoryOrMuscle.toLowerCase().trim();
    if (lower.isEmpty ||
        lower == 'all' ||
        lower == 'all exercise' ||
        lower == 'all exercises') {
      return null;
    }

    switch (lower) {
      case 'chest':
        return {'bodyParts': 'chest'};
      case 'back':
      case 'middle_back':
        return {'bodyParts': 'back'};
      case 'lats':
        return {'targetMuscles': 'lats'};
      case 'traps':
        return {'targetMuscles': 'traps'};
      case 'biceps':
        return {'targetMuscles': 'biceps'};
      case 'triceps':
        return {'targetMuscles': 'triceps'};
      case 'legs':
      case 'quadriceps':
        return {'bodyParts': 'upper legs'};
      case 'calves':
        return {'targetMuscles': 'calves'};
      case 'abdominals':
        return {'bodyParts': 'waist'};
      case 'shoulders':
        return {'bodyParts': 'shoulders'};
      default:
        return {'targetMuscles': lower};
    }
  }

  Future<ExerciseApiResponse> fetchExercisesPage({
    int limit = 20,
    String? cursor,
    String? bodyPart,
    String? targetMuscle,
    String? name,
    String? category,
  }) async {
    final queryParams = <String, String>{
      'limit': limit.clamp(1, 25).toString(),
    };

    if (cursor != null && cursor.isNotEmpty) {
      queryParams['after'] = cursor;
    }

    if (category != null && category.isNotEmpty) {
      final resolved = _resolveFilter(category);
      if (resolved != null) {
        queryParams.addAll(resolved);
      }
    }

    if (bodyPart != null &&
        bodyPart.isNotEmpty &&
        bodyPart.toLowerCase() != 'all') {
      queryParams['bodyParts'] = bodyPart.toLowerCase();
    }
    if (targetMuscle != null && targetMuscle.isNotEmpty) {
      queryParams['targetMuscles'] = targetMuscle.toLowerCase();
    }
    if (name != null && name.trim().isNotEmpty) {
      queryParams['name'] = name.trim();
    }

    final uri = Uri.parse(
      '$baseUrl/exercises',
    ).replace(queryParameters: queryParams);

    try {
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              'User-Agent': 'GetFitGym-UAS/1.0',
              if (apiKey != null && apiKey!.isNotEmpty) 'X-Api-Key': apiKey!,
            },
          )
          .timeout(timeout);

      return _handleResponse(response);
    } on SocketException catch (e) {
      throw ExerciseApiException(
        'Tidak dapat terhubung ke server ExerciseDB. Periksa koneksi internet Anda. ($e)',
      );
    } on TimeoutException {
      throw const ExerciseApiException(
        'Permintaan data ke ExerciseDB melebihi batas waktu (timeout 15 detik). Silakan coba lagi.',
      );
    } on http.ClientException catch (e) {
      throw ExerciseApiException(
        'Tidak dapat terhubung ke server latihan. ($e)',
      );
    } on FormatException catch (e) {
      throw ExerciseApiException(
        'Gagal mengolah format data respons dari server. ($e)',
      );
    } catch (e) {
      if (e is ExerciseApiException) rethrow;
      throw ExerciseApiException(
        'Terjadi kendala saat memuat data latihan: $e',
      );
    }
  }

  /// Simple helper method to fetch exercises matching a category/muscle
  Future<List<ExerciseModel>> fetchExercises(String category) async {
    final res = await fetchExercisesPage(limit: 25, category: category);
    return res.exercises;
  }

  /// Search exercises by name
  Future<List<ExerciseModel>> searchExercises(String query) async {
    final res = await fetchExercisesPage(limit: 25, name: query);
    return res.exercises;
  }

  ExerciseApiResponse _handleResponse(http.Response response) {
    final statusCode = response.statusCode;

    if (statusCode >= 200 && statusCode < 300) {
      final dynamic decoded = json.decode(response.body);

      if (decoded is List) {
        final exercises = decoded
            .whereType<Map<String, dynamic>>()
            .map((item) => ExerciseModel.fromJson(item))
            .toList();
        return ExerciseApiResponse(
          exercises: exercises,
          total: exercises.length,
          hasNextPage: false,
          nextCursor: null,
        );
      }

      if (decoded is! Map<String, dynamic>) {
        throw const ExerciseApiException(
          'Format data JSON dari server tidak sesuai standar.',
        );
      }

      final success = decoded['success'] as bool? ?? false;
      if (!success && !decoded.containsKey('data')) {
        throw ExerciseApiException(
          'Server merespons status gagal.',
          statusCode: statusCode,
        );
      }

      final dataList = decoded['data'];
      if (dataList is! List) {
        throw const ExerciseApiException(
          'Format data latihan tidak berbentuk list.',
        );
      }

      final exercises = dataList
          .whereType<Map<String, dynamic>>()
          .map((item) => ExerciseModel.fromJson(item))
          .toList();

      if (decoded['meta'] is! Map || decoded['meta']['hasNextPage'] is! bool) {
        throw const ExerciseApiException('Metadata pagination tidak valid.');
      }
      final meta = decoded['meta'] as Map<String, dynamic>?;
      final total = meta?['total'] as int? ?? exercises.length;
      final hasNextPage = meta?['hasNextPage'] as bool? ?? false;
      final nextCursor = meta?['nextCursor'] as String?;

      return ExerciseApiResponse(
        exercises: exercises,
        total: total,
        hasNextPage: hasNextPage,
        nextCursor: nextCursor,
      );
    } else if (statusCode == 429) {
      throw const ExerciseApiException(
        'Batas panggilan API (rate limit) tercapai. Silakan tunggu beberapa saat.',
        statusCode: 429,
      );
    } else if (statusCode >= 500) {
      throw ExerciseApiException(
        'Server ExerciseDB sedang mengalami kendala internal.',
        statusCode: statusCode,
      );
    } else {
      throw ExerciseApiException(
        'Permintaan gagal dengan status server: $statusCode',
        statusCode: statusCode,
      );
    }
  }
}
