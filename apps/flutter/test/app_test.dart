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
}
