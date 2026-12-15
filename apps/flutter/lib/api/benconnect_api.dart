import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class ApiException implements Exception {
  const ApiException(this.code, this.status);
  final String code;
  final int status;
  @override
  String toString() => code;
}

class BenConnectApi {
  BenConnectApi({String? baseUrl, FlutterSecureStorage? storage})
      : baseUrl = Uri.parse(baseUrl ?? const String.fromEnvironment(
          'BENCONNECT_API_URL', defaultValue: 'https://benconnect.cyou/api/v1')),
        storage = storage ?? FlutterSecureStorage();

  final Uri baseUrl;
  final FlutterSecureStorage storage;
  final HttpClient _client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  static const _cookieKey = 'benconnect.session';
  String? _cookie;
  Future<bool>? _dartAuthProbe;

  Future<bool> _usesDartAuth() => _dartAuthProbe ??= () async {
    try {
      final health = await request('GET', '/health');
      return health is Map && health['runtime'] == 'dart';
    } on ApiException catch (cause) {
      if (cause.status == 404 || cause.status == 405) return false;
      rethrow;
    }
  }();

  Future<void> restore() async {
    _cookie = await storage.read(key: _cookieKey);
  }

  Future<void> clearSession() async {
    _cookie = null;
    await storage.delete(key: _cookieKey);
  }

  Future<dynamic> request(String method, String path,
      {Map<String, dynamic>? body, Map<String, String>? query}) async {
    if (baseUrl.scheme != 'https' &&
        baseUrl.host != 'localhost' && baseUrl.host != '127.0.0.1') {
      throw const ApiException('insecure_backend', 0);
    }
    final uri = baseUrl.resolve(path).replace(queryParameters: query);
    final attempts = method == 'GET' ? 3 : 1;
    for (var attempt = 0; attempt < attempts; attempt++) {
      try {
        final request = await _client.openUrl(method, uri).timeout(const Duration(seconds: 10));
        request.headers.set(HttpHeaders.acceptHeader, 'application/json');
        request.headers.set(HttpHeaders.acceptLanguageHeader, 'de');
        if (_cookie != null) {
          request.headers.set(HttpHeaders.cookieHeader, _cookie!);
        }
        if (method != 'GET') {
          request.headers.set('Origin', baseUrl.origin);
        }
        if (body != null) {
          request.headers.contentType = ContentType.json;
          request.write(jsonEncode(body));
        }
        final response = await request.close().timeout(const Duration(seconds: 20));
        for (final cookie in response.cookies) {
          if (cookie.name == '__Secure-better-auth.session_token' ||
              cookie.name == 'better-auth.session_token') {
            _cookie = '${cookie.name}=${cookie.value}';
            await storage.write(key: _cookieKey, value: _cookie);
          }
        }
        final content = await utf8.decoder.bind(response).join().timeout(const Duration(seconds: 20));
        dynamic decoded;
        if (content.isNotEmpty) {
          try { decoded = jsonDecode(content); } on FormatException { decoded = null; }
        }
        if (response.statusCode >= 200 && response.statusCode < 300) {
          return decoded;
        }
        final error = decoded is Map ? decoded['error'] : null;
        final code = error is Map ? error['code'] : null;
        if (response.statusCode == 401) {
          await clearSession();
        }
        if (method == 'GET' && response.statusCode >= 500 && attempt + 1 < attempts) {
          await Future<void>.delayed(Duration(milliseconds: 300 * (attempt + 1)));
          continue;
        }
        throw ApiException(code is String ? code : 'http_${response.statusCode}', response.statusCode);
      } on SocketException {
        if (attempt + 1 == attempts) {
          throw const ApiException('offline', 0);
        }
      } on TimeoutException {
        if (attempt + 1 == attempts) {
          throw const ApiException('timeout', 0);
        }
      }
    }
    throw const ApiException('unavailable', 0);
  }

  Future<Map<String, dynamic>?> session() async {
    final data = await request('GET', await _usesDartAuth()
        ? '/api/v1/auth/session' : '/api/auth/get-session');
    if (data is! Map || data['user'] is! Map) {
      return null;
    }
    final user = Map<String, dynamic>.from(data['user'] as Map);
    return user['emailVerified'] == true ? user : null;
  }

  Future<Map<String, dynamic>> signIn(String email, String password) async {
    await request('POST', await _usesDartAuth()
        ? '/api/v1/auth/sign-in' : '/api/auth/sign-in/email',
        body: {'email': email.trim(), 'password': password});
    final user = await session();
    if (user == null) {
      throw const ApiException('unauthenticated', 401);
    }
    return user;
  }

  Future<void> signOut() async {
    try {
      await request('POST', await _usesDartAuth()
          ? '/api/v1/auth/sign-out' : '/api/auth/sign-out');
    } finally { await clearSession(); }
  }

  Future<List<Map<String, dynamic>>> rooms([String query = '']) async {
    final data = await request('GET', '/api/v1/rooms', query: {'q': query});
    return _maps(data);
  }

  Future<List<Map<String, dynamic>>> bookings() async =>
      _maps(await request('GET', '/api/v1/bookings'));

  Future<List<Map<String, dynamic>>> groups([String query = '']) async =>
      _maps(await request('GET', '/api/v1/groups', query: {'q': query}));

  Future<void> changeMembership(String id, bool join) => request('POST',
      '/api/v1/groups/$id/${join ? 'join' : 'leave'}').then((_) {});

  Future<void> createGroup(Map<String, dynamic> input) =>
      request('POST', '/api/v1/groups', body: input).then((_) {});

  Future<void> deleteGroup(String id) =>
      request('POST', '/api/v1/groups/$id/delete').then((_) {});

  Future<String> applyAsTutor({required String birthDate, required String responsibilityName,
      String? guardianEmail}) async {
    if (_cookie == null) throw const ApiException('unauthenticated', 401);
    final request = await _client.postUrl(baseUrl.resolve('/Tutor/apply'))
        .timeout(const Duration(seconds: 10));
    request.followRedirects = false;
    request.headers.set(HttpHeaders.cookieHeader, _cookie!);
    request.headers.set('Origin', baseUrl.origin);
    request.headers.contentType = ContentType('application', 'x-www-form-urlencoded', charset: 'utf-8');
    request.write(Uri(queryParameters: {
      'birthDate': birthDate,
      'guardianEmail': guardianEmail?.trim() ?? '',
      'terms': 'accepted',
      'agreement': '2026-12-15',
      'responsibilityName': responsibilityName.trim(),
      'responsibility': '2026-12-15',
    }).query);
    final response = await request.close().timeout(const Duration(seconds: 20));
    await response.drain<void>().timeout(const Duration(seconds: 20));
    if (response.statusCode == 303) {
      final location = response.headers.value(HttpHeaders.locationHeader);
      final result = location == null ? null : Uri.parse(location).queryParameters['result'];
      if (result == 'submitted' || result == 'sent') return result!;
      if (result != null) throw ApiException(result, 422);
    }
    if (response.statusCode == 302 || response.statusCode == 401) {
      throw const ApiException('unauthenticated', 401);
    }
    throw ApiException('http_${response.statusCode}', response.statusCode);
  }

  Future<Map<String, dynamic>> createBooking(Map<String, dynamic> input) async =>
      Map<String, dynamic>.from(await request('POST', '/api/v1/bookings', body: input) as Map);

  Future<void> cancelBooking(String id) =>
      request('POST', '/api/v1/bookings/$id/cancel').then((_) {});

  List<Map<String, dynamic>> _maps(dynamic data) => data is List
      ? data.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList()
      : <Map<String, dynamic>>[];

  void close() => _client.close(force: true);
}
