import 'package:benconnect_app/api/benconnect_api.dart';
import 'package:benconnect_app/app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeApi extends BenConnectApi {
  @override
  Future<Map<String, dynamic>> signIn(String email, String password) async {
    if (email == 'valid@example.test' && password == 'a-password') {
      return {'name': 'Test', 'email': email};
    }
    throw const ApiException('invalid_credentials', 401);
  }
}

class DartBackendApi extends BenConnectApi {
  final paths = <String>[];
  @override
  Future<dynamic> request(String method, String path,
      {Map<String, dynamic>? body, Map<String, String>? query}) async {
    paths.add(path);
    if (path.startsWith('/api/auth/')) {
      throw const ApiException('not_found', 404);
    }
    if (path == '/api/v1/auth/sign-in') {
      return {'user': {'name': 'Test'}};
    }
    if (path == '/api/v1/auth/session') {
      return {'user': {
        'name': 'Test', 'email': 'valid@example.test', 'emailVerified': true,
      }};
    }
    throw const ApiException('not_found', 404);
  }
}

void main() {
  test('request key is a version 4 UUID', () {
    final keys = List.generate(50, (_) => randomUuid());
    expect(keys.toSet().length, 50);
    for (final key in keys) {
      expect(key, matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
    }
  });

  testWidgets('sign-in reports an authentication error', (tester) async {
    await tester.pumpWidget(MaterialApp(home: SignInPage(api: FakeApi(), onSignedIn: (_) {})));
    await tester.enterText(find.byType(TextField).first, 'bad@example.test');
    await tester.enterText(find.byType(TextField).last, 'wrong');
    await tester.tap(find.text('Anmelden'));
    await tester.pumpAndSettle();
    expect(find.textContaining('invalid_credentials'), findsOneWidget);
  });

  test('sign-in uses the Dart session endpoint when Better Auth is absent', () async {
    final api = DartBackendApi();
    final user = await api.signIn('valid@example.test', 'a-password');
    expect(user['name'], 'Test');
    expect(api.paths, [
      '/api/auth/sign-in/email', '/api/v1/auth/sign-in',
      '/api/auth/get-session', '/api/v1/auth/session',
    ]);
  });
}
