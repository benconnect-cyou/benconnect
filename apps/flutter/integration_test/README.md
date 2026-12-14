Integrationstests benötigen einen isolierten BenConnect-Testserver mit Testkonten und
Testdaten. Es werden keine Produktionskonten verwendet. Start: `flutter test integration_test`
nach Konfiguration des Testservers über `--dart-define=BENCONNECT_API_URL=...`.
