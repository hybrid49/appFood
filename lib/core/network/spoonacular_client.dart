import 'package:dio/dio.dart';

class QuotaExceededException implements Exception {
  QuotaExceededException([this.message = 'Quota API Spoonacular atteint pour aujourd\'hui.']);
  final String message;
  @override
  String toString() => message;
}

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;
  @override
  String toString() => message;
}

class SpoonacularClient {
  SpoonacularClient({required String apiKey, Dio? dio})
      : _apiKey = apiKey,
        _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: 'https://api.spoonacular.com',
                connectTimeout: const Duration(seconds: 20),
                receiveTimeout: const Duration(seconds: 20),
              ),
            ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          options.queryParameters = {
            ...options.queryParameters,
            'apiKey': _apiKey,
          };
          handler.next(options);
        },
        onError: (error, handler) {
          if (error.response?.statusCode == 402) {
            handler.reject(
              DioException(
                requestOptions: error.requestOptions,
                response: error.response,
                type: DioExceptionType.badResponse,
                error: QuotaExceededException(),
              ),
            );
            return;
          }
          handler.next(error);
        },
      ),
    );
  }

  final Dio _dio;
  final String _apiKey;

  Future<Map<String, dynamic>> complexSearch({
    String? query,
    String diet = 'vegetarian',
    int number = 20,
    int offset = 0,
    bool addRecipeInformation = true,
    int? maxReadyTime,
    String? intolerances,
    String? excludeIngredients,
  }) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/recipes/complexSearch',
        queryParameters: {
          if (query != null && query.isNotEmpty) 'query': query,
          'diet': diet,
          'number': number,
          'offset': offset,
          'addRecipeInformation': addRecipeInformation,
          if (maxReadyTime != null) 'maxReadyTime': maxReadyTime,
          if (intolerances != null && intolerances.isNotEmpty)
            'intolerances': intolerances,
          if (excludeIngredients != null && excludeIngredients.isNotEmpty)
            'excludeIngredients': excludeIngredients,
        },
      );
      return response.data ?? {};
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<Map<String, dynamic>> getSimilarRecipes(int id, {int number = 6}) async {
    try {
      final response = await _dio.get<List<dynamic>>(
        '/recipes/$id/similar',
        queryParameters: {'number': number},
      );
      return {'results': response.data ?? []};
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<List<dynamic>> findByIngredients({
    required List<String> ingredients,
    int number = 20,
    int ranking = 2,
    bool ignorePantry = true,
  }) async {
    try {
      final response = await _dio.get<List<dynamic>>(
        '/recipes/findByIngredients',
        queryParameters: {
          'ingredients': ingredients.join(','),
          'number': number,
          'ranking': ranking,
          'ignorePantry': ignorePantry,
        },
      );
      return response.data ?? [];
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<Map<String, dynamic>> getRecipeInformation(
    int id, {
    bool includeNutrition = false,
  }) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/recipes/$id/information',
        queryParameters: {
          'includeNutrition': includeNutrition,
        },
      );
      return response.data ?? {};
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<List<dynamic>> autocompleteIngredient({
    required String query,
    int number = 8,
  }) async {
    try {
      final response = await _dio.get<List<dynamic>>(
        '/food/ingredients/autocomplete',
        queryParameters: {
          'query': query,
          'number': number,
        },
      );
      return response.data ?? [];
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Exception _mapError(DioException e) {
    if (e.error is QuotaExceededException) {
      return e.error as QuotaExceededException;
    }
    if (e.response?.statusCode == 402) {
      return QuotaExceededException();
    }
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.connectionError) {
      return ApiException('Pas de connexion réseau. Vérifiez votre connexion.');
    }
    final status = e.response?.statusCode;
    final data = e.response?.data;
    final msg = data is Map && data['message'] != null
        ? data['message'].toString()
        : e.message ?? 'Erreur API inconnue';
    return ApiException(msg, statusCode: status);
  }
}
