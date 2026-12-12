# BenConnect Flutter

Der Flutter-Client kann für Android und als Web-App gebaut werden. Die produktive Webseite unter `benconnect.cyou` verwendet derzeit weiterhin `docs/` und den Python-Server. Der Flutter-Web-Build ersetzt diese Kombination noch nicht.

## Web-Build

```sh
flutter pub get
flutter build web --release --no-wasm-dry-run
```

Das Ergebnis liegt in `build/web/`. Bei einer lokalen Entwicklung mit dem Backend auf demselben Origin verwendet der Client die aktuelle Origin als API-Basis. Für einen anderen lokalen Backend-Port kann `--dart-define=API_BASE_URL=http://127.0.0.1:5000` verwendet werden.

**Nicht direkt produktiv ausliefern:** Der Web-Client speichert seinen API-Token aktuell im Browser-Speicher. Vor einem Wechsel der öffentlichen Webseite muss die Anmeldung auf eine geschützte Sitzung umgestellt und gegen die bestehende API getestet werden. Der Python-Server muss außerdem für eine vollständige Dart-Migration ersetzt werden.
