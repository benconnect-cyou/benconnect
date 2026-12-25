import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../storage/token_store.dart';
import 'api_error.dart';

/// Zentrale API-Schicht: alle Features sprechen ausschließlich über [ApiClient] mit dem Backend.
class ApiClient {
  ApiClient({
    required TokenStore tokens,
    Dio? dio,
    void Function()? onUnauthorized,
  }) : _dio =
           dio ??
           Dio(
             BaseOptions(
               baseUrl: AppConfig.apiBaseUrl,
               connectTimeout: const Duration(seconds: 10),
               receiveTimeout: const Duration(seconds: 15),
               headers: {'Accept': 'application/json'},
             ),
           ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await tokens.read();
          if (token != null) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) {
          // Ein abgelaufenes oder widerrufenes Token beendet die lokale Sitzung.
          if (error.response?.statusCode == 401) {
            onUnauthorized?.call();
          }
          handler.next(error);
        },
      ),
    );
  }

  final Dio _dio;

  Future<T> get<T>(String path, {Map<String, dynamic>? query}) =>
      _send(() => _dio.get<T>(path, queryParameters: query));

  Future<T> post<T>(String path, {Object? body}) =>
      _send(() => _dio.post<T>(path, data: body));

  /// Für Aktionen ohne Antwortkörper (HTTP 204), z. B. beitreten oder verlassen.
  Future<void> postEmpty(String path, {Object? body}) async {
    try {
      await _dio.post<void>(path, data: body);
    } on DioException catch (error) {
      throw ApiError.fromDio(error);
    }
  }

  Future<T> _send<T>(Future<Response<T>> Function() request) async {
    try {
      final response = await request();
      final data = response.data;
      if (data == null) {
        throw const ApiError(
          code: 'unavailable',
          message: 'Leere Antwort vom Server.',
        );
      }
      return data;
    } on DioException catch (error) {
      throw ApiError.fromDio(error);
    }
  }
}

final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient(
    tokens: ref.watch(tokenStoreProvider),
    onUnauthorized: () => ref.read(sessionExpiryProvider.notifier).expired(),
  );
});

/// Meldet, dass der Server die Sitzung nicht mehr akzeptiert. Der Auth-Controller reagiert darauf.
class SessionExpiry extends Notifier<int> {
  @override
  int build() => 0;

  void expired() => state++;
}

final sessionExpiryProvider = NotifierProvider<SessionExpiry, int>(
  SessionExpiry.new,
);
