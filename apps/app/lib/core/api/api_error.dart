import 'package:dio/dio.dart';

/// Einheitlicher Fehler für alle API-Aufrufe. Die UI zeigt nur `message`.
class ApiError implements Exception {
  const ApiError({required this.code, required this.message, this.statusCode});

  /// Maschinenlesbarer Code aus der API (z. B. `invalid_credentials`).
  final String code;

  /// Verständliche, deutsche Meldung für Nutzerinnen und Nutzer.
  final String message;
  final int? statusCode;

  static const _messages = <String, String>{
    'invalid_credentials': 'E-Mail oder Passwort stimmt nicht.',
    'rate_limited': 'Zu viele Versuche. Bitte warte einen Moment.',
    'invalid_origin': 'Diese Anfrage wurde aus Sicherheitsgründen abgelehnt.',
    'unauthorized': 'Bitte melde dich erneut an.',
    'unauthenticated': 'Bitte melde dich erneut an.',
    'not_found': 'Der Eintrag wurde nicht gefunden.',
    'unavailable': 'Der Dienst ist gerade nicht erreichbar.',
    'network': 'Keine Verbindung zum Server. Prüfe dein Netzwerk.',
  };

  /// Wandelt einen Dio-Fehler in einen [ApiError] um, ohne Serverdetails preiszugeben.
  factory ApiError.fromDio(DioException error) {
    final status = error.response?.statusCode;
    final data = error.response?.data;
    var code = 'network';
    if (data is Map &&
        data['error'] is Map &&
        data['error']['code'] is String) {
      code = data['error']['code'] as String;
    } else if (status == 401) {
      code = 'unauthorized';
    } else if (status == 404) {
      code = 'not_found';
    } else if (status == 429) {
      code = 'rate_limited';
    } else if (status == 403) {
      code = 'invalid_origin';
    } else if (status != null && status >= 500) {
      code = 'unavailable';
    }
    return ApiError(
      code: code,
      message:
          _messages[code] ?? 'Unbekannter Fehler. Bitte versuche es erneut.',
      statusCode: status,
    );
  }

  @override
  String toString() => 'ApiError($code, $statusCode)';
}
