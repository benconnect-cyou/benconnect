import 'package:benconnect_app/core/api/api_error.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

DioException _error(int? status, [Object? data]) {
  final options = RequestOptions(path: '/test');
  return DioException(
    requestOptions: options,
    response: status == null
        ? null
        : Response(requestOptions: options, statusCode: status, data: data),
    type: status == null
        ? DioExceptionType.connectionError
        : DioExceptionType.badResponse,
  );
}

void main() {
  group('ApiError.fromDio', () {
    test('uses the server error code when present', () {
      final error = ApiError.fromDio(
        _error(401, {
          'error': {'code': 'invalid_credentials'},
        }),
      );
      expect(error.code, 'invalid_credentials');
      expect(error.message, 'E-Mail oder Passwort stimmt nicht.');
      expect(error.statusCode, 401);
    });

    test('maps rate limiting to a friendly message', () {
      final error = ApiError.fromDio(_error(429));
      expect(error.code, 'rate_limited');
      expect(error.message, 'Zu viele Versuche. Bitte warte einen Moment.');
    });

    test('maps server errors without exposing details', () {
      final error = ApiError.fromDio(_error(500, 'stack trace: secret'));
      expect(error.code, 'unavailable');
      expect(error.message, 'Der Dienst ist gerade nicht erreichbar.');
      expect(error.message, isNot(contains('secret')));
    });

    test('reports a network failure when there is no response', () {
      final error = ApiError.fromDio(_error(null));
      expect(error.code, 'network');
      expect(error.statusCode, isNull);
    });
  });
}
