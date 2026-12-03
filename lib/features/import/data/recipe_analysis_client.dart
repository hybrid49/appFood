import 'package:dio/dio.dart';

import 'analyzed_recipe.dart';

bool canLaunchAnalysis({
  required AnalysisPhase phase,
  required bool hasVideo,
}) {
  final busy = phase == AnalysisPhase.preparing ||
      phase == AnalysisPhase.uploading ||
      phase == AnalysisPhase.analyzing;
  return hasVideo && !busy;
}

enum AnalysisPhase {
  idle,
  preparing,
  uploading,
  analyzing,
  done,
  error,
}

class RecipeAnalysisException implements Exception {
  RecipeAnalysisException(this.message);
  final String message;

  @override
  String toString() => message;
}

class RecipeAnalysisClient {
  RecipeAnalysisClient({Dio? dio, String? baseUrl})
      : _baseUrl = baseUrl,
        _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 20),
                sendTimeout: const Duration(minutes: 3),
                receiveTimeout: const Duration(minutes: 4),
              ),
            );

  final Dio _dio;
  final String? _baseUrl;

  Future<AnalyzedRecipe> analyze({
    required String videoPath,
    String? description,
    String? sourceUrl,
    String sourcePlatform = 'instagram',
    void Function(AnalysisPhase phase)? onPhase,
  }) async {
    final baseUrl = _baseUrl;
    if (baseUrl == null || baseUrl.isEmpty) {
      throw RecipeAnalysisException(
        'Serveur d’analyse non configuré. Ajoutez APPFOOD_API_BASE_URL dans le fichier .env.',
      );
    }

    onPhase?.call(AnalysisPhase.uploading);
    try {
      final form = FormData.fromMap({
        'video': await MultipartFile.fromFile(videoPath, filename: 'recipe.mp4'),
        if (description != null && description.trim().isNotEmpty)
          'description': description.trim(),
        if (sourceUrl != null && sourceUrl.trim().isNotEmpty)
          'sourceUrl': sourceUrl.trim(),
        'sourcePlatform': sourcePlatform,
      });

      final response = await _dio.post(
        '$baseUrl/api/recipes/analyze',
        data: form,
        onSendProgress: (sent, total) {
          if (total > 0 && sent >= total) {
            onPhase?.call(AnalysisPhase.analyzing);
          }
        },
      );
      final raw = response.data;
      if (raw is! Map) {
        throw RecipeAnalysisException(
          'Le serveur n’a pas renvoyé de recette.',
        );
      }
      return AnalyzedRecipe.fromJson(Map<String, dynamic>.from(raw));
    } on RecipeAnalysisException {
      rethrow;
    } on DioException catch (error) {
      throw RecipeAnalysisException(_messageFor(error));
    }
  }

  String _messageFor(DioException error) {
    return analysisErrorMessage(
      data: error.response?.data,
      type: error.type,
    );
  }
}

String analysisErrorMessage({
  required Object? data,
  required DioExceptionType type,
}) {
  if (data is Map && data['error'] is Map) {
    final message = (data['error'] as Map)['message'];
    if (message is String && message.trim().isNotEmpty) {
      return message.trim();
    }
  }
  switch (type) {
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
      return 'Le serveur a mis trop de temps à répondre. Vous pouvez relancer l’analyse.';
    case DioExceptionType.connectionError:
      return 'Impossible de joindre le serveur d’analyse.';
    default:
      return 'L’analyse a échoué. Vous pouvez relancer.';
  }
}
