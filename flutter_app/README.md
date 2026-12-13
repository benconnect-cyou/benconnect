# BenConnect Flutter

Der Flutter-Client kann für Android und als Web-App gebaut werden. Die produktive Webseite unter `benconnect.cyou` verwendet derzeit weiterhin `docs/` und den Python-Server. Der Flutter-Web-Build ersetzt diese Kombination noch nicht.

## Web-Build

```sh
flutter pub get
flutter build web --release --no-wasm-dry-run
```

Das Ergebnis liegt in `build/web/`. Bei einer lokalen Entwicklung mit dem Backend auf demselben Origin verwendet der Client die aktuelle Origin als API-Basis. Für einen anderen lokalen Backend-Port kann `--dart-define=API_BASE_URL=http://127.0.0.1:5000` verwendet werden.

Bei gleichem Origin nutzt der Web-Client eine HttpOnly-Sitzung und speichert keinen API-Token im Browser-Speicher. Eine Entwicklung mit abweichender API-Origin nutzt weiterhin einen Bearer-Token und ist ausschließlich für lokale Tests vorgesehen.

**Nicht direkt produktiv ausliefern:** Die übrigen Seiten, Serverfunktionen und Datenbankzugriffe sind noch nicht nach Dart portiert. Der Python-Server muss für eine vollständige Dart-Migration ersetzt werden.
