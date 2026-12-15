# BenConnect Flutter

Native Flutter-Oberfläche für bestehende BenConnect-Konten. Der Code liegt unter
`apps/flutter`; die Webanwendung und die Datenbank werden nicht direkt angesprochen.

## Stand

Implementiert: Anmeldung mit bestehendem Better-Auth-Konto, verschlüsselt gespeicherter
Sitzungscookie, automatische Sitzungsprüfung, Abmeldung, Dashboard, allgemeine
Lerngruppen (Suche, Erstellen, Beitreten, Verlassen, eigene Gruppen löschen),
Raumliste und freie einstündige Zeitfenster,
Buchung und Stornierung, Buchungsliste, responsive Seitenleiste und untere Navigation.
Die Buchungsregeln prüft weiterhin der Server.
Die Tutor-Bewerbung ist unter „Einstellungen“ verfügbar und verwendet den
bestehenden Website-Endpunkt einschließlich Elternzustimmung für Minderjährige.

Noch offen: Registrierung, Verifizierung, Passwort-Reset, Biometrie,
Schulgruppen und Gruppenverwaltung, Partnerportal, Adminbereich, integrierter
Kalender, Push, Profileinstellungen, Kontolöschung, vollständige Übersetzungen,
Store-Freigaben. Impressum, Datenschutz und Nutzungsbedingungen sind als lokale
deutsche Texte vor und nach Anmeldung verfügbar. Die übrigen Oberflächen werden nicht als vorhanden
vorgegeben. Ein produktiver Rollout ist bis zu ihrer Umsetzung und erfolgreichen
Gerätetests nicht freigegeben.

## Intel-Mac ohne Homebrew

1. Installiere Xcode 15.2 aus Apple Developer Downloads und wähle es mit
   `sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer` aus.
2. Entpacke Flutter 3.29.3 für Intel-Macs in ein Verzeichnis deiner Wahl und füge
   dessen `bin`-Verzeichnis zum `PATH` hinzu. Prüfe `flutter --version`.
3. Installiere CocoaPods über RubyGems (`sudo gem install cocoapods`) oder eine
   benutzereigene Ruby-Installation. Prüfe `pod --version`.
4. Führe im App-Verzeichnis `flutter pub get` aus. Flutter erzeugt dabei seine
   lokalen Xcode-Konfigurationen. Dateien wie `Generated.xcconfig`,
   `FlutterInputs.xcfilelist` und `FlutterOutputs.xcfilelist` werden absichtlich
   nicht versioniert. Bei fehlenden Dateien zuerst `flutter pub get`, dann den
   Flutter-Build ausführen; Xcode erst danach direkt öffnen.

## Start und Builds

```sh
cd apps/flutter
flutter pub get
flutter run -d macos
flutter build macos --debug
flutter build ios --simulator
open ios/Runner.xcworkspace
open macos/Runner.xcworkspace
flutter build apk --debug
```

Standard-API: `https://benconnect.cyou/api/v1`. Für einen anderen Server:
`--dart-define=BENCONNECT_API_URL=https://staging.example/api/v1`.
Produktionsadressen müssen HTTPS verwenden; localhost ist für Entwicklung zugelassen.
Es werden keine API-Schlüssel oder Datenbank-Zugangsdaten in der App gespeichert.

Die App erkennt den aktiven Dart-Webserver über `/health`. Dort nutzt sie
`/api/v1/auth/sign-in`, `/api/v1/auth/session` und `/api/v1/auth/sign-out`.
Auf dem Next.js-Rückfallserver nutzt sie `/api/auth/sign-in/email`,
`/api/auth/get-session` und `/api/auth/sign-out`.
Außerdem nutzt sie die in `docs/openapi.yaml` beschriebenen
`/api/v1/rooms`, `/api/v1/bookings` und `/api/v1/groups`-Endpunkte.
Sie sendet bei Schreibzugriffen die konfigurierte Origin. Der Backend-Server muss
Registrierung und Zugriffsrechte wie auf der Website konfigurieren.

## Tests und Fehlerbehebung

```sh
flutter analyze
flutter test
```

API-Integrationstests benötigen einen isolierten Testserver; niemals
Produktivkonten oder Schülerdaten verwenden. Bei `cpuinfo_macos.cc:42` außerhalb
normaler Terminal-Sitzungen die Ausführung ohne eingeschränkte Sandbox wiederholen.
Bei CocoaPods-Fehlern `pod --version`, `xcode-select -p` und `flutter doctor -v`
prüfen. Bei iOS-Buildfehlern zuerst `flutter pub get` und `flutter build ios --simulator`
ausführen. Das Xcode-Projekt allein ersetzt nicht die Flutter-Generierung.

## Store-Vorbereitung

Vor App Store und Play Store müssen alle offenen Produktfunktionen, Rechtstexte,
Barrierefreiheit, Datenschutzprüfung, Geräte- und Integrationstests abgeschlossen
sein. Danach Signierung, Provisioning Profiles, App-Icons, Screenshots und
Store-Metadaten einrichten. Push benötigt später APNs- und Android-Zugangsdaten
sowie serverseitige Registrierung und Einwilligungssteuerung.

## Prüfstand 14.12.2026

`plutil -lint` für die Xcode-Projekte und Entitlements, `xcodebuild -list`
für das macOS-Projekt, Ruby-Syntaxprüfung der Podfiles, OpenAPI-YAML-Parsing
und `git diff --check` liefen lokal erfolgreich. `flutter pub get`,
`flutter analyze`, `flutter test` sowie iOS-/macOS-/Android-Builds konnten
wegen eines Dart-VM-Abbruchs (`cpuinfo_macos.cc:42`) in der aktuellen
Ausführungsumgebung nicht laufen. Die GitHub-Actions-Ergebnisse sind bis zur
ersten CI-Ausführung unbestätigt.
