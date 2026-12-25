import '../../../core/api/api_client.dart';
import '../../../core/api/api_error.dart';
import '../../../core/storage/token_store.dart';
import '../domain/current_user.dart';

/// Anmeldung und Sitzung gegen `/api/v1/native/auth/*`.
class AuthRepository {
  AuthRepository({required this.api, required this.tokens});

  final ApiClient api;
  final TokenStore tokens;

  Future<CurrentUser> signIn({
    required String email,
    required String password,
  }) async {
    final body = await api.post<Map<String, dynamic>>(
      '/native/auth/token',
      body: {'email': email.trim(), 'password': password},
    );
    final token = body['accessToken'];
    final user = body['user'];
    if (token is! String || user is! Map) {
      throw const ApiError(
        code: 'unavailable',
        message: 'Unerwartete Antwort vom Server.',
      );
    }
    await tokens.write(token);
    return CurrentUser.fromJson(Map<String, dynamic>.from(user));
  }

  /// Gibt den angemeldeten Nutzer zurück oder `null`, wenn keine gültige Sitzung besteht.
  Future<CurrentUser?> restoreSession() async {
    if (await tokens.read() == null) return null;
    try {
      final body = await api.get<Map<String, dynamic>>('/native/auth/me');
      return CurrentUser.fromJson(
        Map<String, dynamic>.from(body['user'] as Map),
      );
    } on ApiError catch (error) {
      if (error.code == 'unauthorized' || error.code == 'unauthenticated') {
        await tokens.clear();
        return null;
      }
      rethrow;
    }
  }

  /// Widerruft die Sitzung auf dem Server. Das lokale Token wird in jedem Fall gelöscht.
  Future<void> signOut() async {
    try {
      await api.post<dynamic>('/native/auth/revoke');
    } on ApiError {
      // Ein Netzwerkfehler darf die lokale Abmeldung nicht verhindern.
    } finally {
      await tokens.clear();
    }
  }
}
