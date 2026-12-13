# BenConnect Flutter

Der Flutter-Client kann für Android und als Web-App gebaut werden. Die produktive Webseite unter `benconnect.cyou` verwendet derzeit weiterhin `docs/` und den Python-Server. Der Flutter-Web-Build ersetzt diese Kombination noch nicht.

## Web-Build

```sh
flutter pub get
flutter build web --release --no-wasm-dry-run --no-web-resources-cdn
```

Das Ergebnis liegt in `build/web/`. Bei einer lokalen Entwicklung mit dem Backend auf demselben Origin verwendet der Client die aktuelle Origin als API-Basis. Für einen anderen lokalen Backend-Port kann `--dart-define=API_BASE_URL=http://127.0.0.1:5000` verwendet werden.

## Docker-Vorschau

Im Repository-Stammverzeichnis baut `Dockerfile.flutter-web` die Flutter-Web-App und liefert sie gemeinsam mit der bestehenden API aus:

```sh
docker build -f Dockerfile.flutter-web -t benconnect-flutter-web .
docker run --rm -p 8080:8080 -e FLASK_SECRET_KEY=lokal-nur-zum-testen benconnect-flutter-web
```

Die Startseite leitet im Docker-Image auf die Flutter-Oberfläche unter `/app/` weiter. Die bisherigen HTML-Routen bleiben direkt erreichbar. Ohne MongoDB-Verbindung verwendet der Server nur für lokale Tests seinen flüchtigen Fallback-Speicher. Der Vorschau-Container verwendet dafür standardmäßig einen Worker. Für persistente Daten müssen `MONGODB_URI`, `MONGODB_DB` und `MONGODB_REQUIRED=1` gesetzt werden; mit MongoDB kann `WEB_CONCURRENCY` erhöht werden.

Bei gleichem Origin nutzt der Web-Client eine HttpOnly-Sitzung und speichert keinen API-Token im Browser-Speicher. Eine Entwicklung mit abweichender API-Origin nutzt weiterhin einen Bearer-Token und ist ausschließlich für lokale Tests vorgesehen.

**Nicht direkt produktiv ausliefern:** Die übrigen Seiten, Serverfunktionen und Datenbankzugriffe sind noch nicht nach Dart portiert. Der Python-Server muss für eine vollständige Dart-Migration ersetzt werden.
