import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_error.dart';
import '../../../core/storage/token_store.dart';
import '../data/auth_repository.dart';
import '../domain/current_user.dart';

enum AuthStatus { unknown, signedOut, signedIn }

class AuthState {
  const AuthState({
    required this.status,
    this.user,
    this.errorMessage,
    this.busy = false,
  });

  const AuthState.unknown() : this(status: AuthStatus.unknown);

  final AuthStatus status;
  final CurrentUser? user;
  final String? errorMessage;
  final bool busy;

  AuthState copyWith({
    AuthStatus? status,
    CurrentUser? user,
    String? errorMessage,
    bool clearError = false,
    bool? busy,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: user ?? this.user,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      busy: busy ?? this.busy,
    );
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    api: ref.watch(apiClientProvider),
    tokens: ref.watch(tokenStoreProvider),
  );
});

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);

class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() {
    // Läuft die Sitzung ab, wird der Nutzer abgemeldet.
    ref.listen<int>(sessionExpiryProvider, (_, _) {
      state = const AuthState(
        status: AuthStatus.signedOut,
        errorMessage: 'Bitte melde dich erneut an.',
      );
    });
    return const AuthState.unknown();
  }

  /// Wird beim Start der App einmal aufgerufen.
  Future<void> restore() async {
    try {
      final user = await ref.read(authRepositoryProvider).restoreSession();
      state = user == null
          ? const AuthState(status: AuthStatus.signedOut)
          : AuthState(status: AuthStatus.signedIn, user: user);
    } on ApiError {
      // Ohne Verbindung bleibt der Nutzer abgemeldet, statt die App zu blockieren.
      state = const AuthState(status: AuthStatus.signedOut);
    }
  }

  Future<void> signIn(String email, String password) async {
    state = state.copyWith(busy: true, clearError: true);
    try {
      final user = await ref
          .read(authRepositoryProvider)
          .signIn(email: email, password: password);
      state = AuthState(status: AuthStatus.signedIn, user: user);
    } on ApiError catch (error) {
      state = state.copyWith(busy: false, errorMessage: error.message);
    }
  }

  Future<void> signOut() async {
    await ref.read(authRepositoryProvider).signOut();
    state = const AuthState(status: AuthStatus.signedOut);
  }
}
