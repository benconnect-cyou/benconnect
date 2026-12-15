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
    if (path == '/health') {
      return {'status': 'ok', 'runtime': 'dart'};
    }
    if (path.startsWith('/api/auth/')) {
      throw const ApiException('method_not_allowed', 405);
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

class NextBackendApi extends BenConnectApi {
  final paths = <String>[];
  @override
  Future<dynamic> request(String method, String path,
      {Map<String, dynamic>? body, Map<String, String>? query}) async {
    paths.add(path);
    if (path == '/health') throw const ApiException('not_found', 404);
    if (path == '/api/auth/sign-in/email') return {'ok': true};
    if (path == '/api/auth/get-session') {
      return {'user': {
        'name': 'Test', 'email': 'valid@example.test', 'emailVerified': true,
      }};
    }
    throw const ApiException('not_found', 404);
  }
}

class GroupsApi extends BenConnectApi {
  Map<String, dynamic>? created;
  @override
  Future<List<Map<String, dynamic>>> groups([String query = '']) async => [];
  @override
  Future<void> createGroup(Map<String, dynamic> input) async { created = input; }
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

  test('sign-in selects the active Dart auth endpoints', () async {
    final api = DartBackendApi();
    final user = await api.signIn('valid@example.test', 'a-password');
    expect(user['name'], 'Test');
    expect(api.paths, [
      '/health', '/api/v1/auth/sign-in', '/api/v1/auth/session',
    ]);
  });

  test('sign-in keeps the Next.js auth endpoints for the fallback server', () async {
    final api = NextBackendApi();
    final user = await api.signIn('valid@example.test', 'a-password');
    expect(user['name'], 'Test');
    expect(api.paths, [
      '/health', '/api/auth/sign-in/email', '/api/auth/get-session',
    ]);
  });

  testWidgets('group dialog validates fields before creating a group', (tester) async {
    final api = GroupsApi();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: GroupsPage(api: api))));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Gruppe erstellen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Erstellen'));
    await tester.pumpAndSettle();
    expect(api.created, isNull);
    expect(find.text('Lerngruppe erstellen'), findsOneWidget);
    expect(find.text('10 bis 1000 Zeichen erforderlich'), findsOneWidget);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), '  Mathe Club  ');
    await tester.enterText(fields.at(1), 'Mathematik');
    await tester.enterText(fields.at(2), 'Wir lernen gemeinsam Algebra.');
    await tester.enterText(fields.at(3), '12');
    await tester.tap(find.text('Erstellen'));
    await tester.pumpAndSettle();
    expect(find.text('Lerngruppe erstellen'), findsNothing);
    expect(api.created, {
      'name': 'Mathe Club', 'subject': 'Mathematik',
      'description': 'Wir lernen gemeinsam Algebra.', 'capacity': 12,
    });
  });
}
