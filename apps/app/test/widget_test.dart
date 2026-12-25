import 'package:benconnect_app/core/storage/token_store.dart';
import 'package:benconnect_app/main.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

/// Speicher ohne Gerätezugriff: kein gespeichertes Token, damit die App zur Anmeldung führt.
class _EmptyTokenStore extends TokenStore {
  _EmptyTokenStore() : super(const FlutterSecureStorage());

  @override
  Future<String?> read() async => null;
}

void main() {
  testWidgets('shows the sign-in page when no session exists', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [tokenStoreProvider.overrideWithValue(_EmptyTokenStore())],
        child: const BenConnectApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Anmelden'), findsWidgets);
    expect(find.text('E-Mail-Adresse'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(2));
  });

  testWidgets('applies the BenConnect theme in light and dark mode', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [tokenStoreProvider.overrideWithValue(_EmptyTokenStore())],
        child: const BenConnectApp(),
      ),
    );
    await tester.pumpAndSettle();

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.theme?.useMaterial3, isTrue);
    expect(app.darkTheme?.brightness, Brightness.dark);
  });
}
