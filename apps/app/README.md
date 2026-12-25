# BenConnect App (Flutter)

Flutter-Client für BenConnect. Die App spricht ausschließlich über die native API `/api/v1/native/*` mit dem Backend (siehe `docs/native-openapi.yaml`).

## Aufbau

```
lib/
  core/        API-Schicht (Dio), Token-Speicher (Secure Storage), Theme, Router, Konfiguration
  features/    auth, groups, rooms, shell (feature-first, je Data / Domain / Presentation)
test/          Unit- und Widget-Tests
```

- State: Riverpod (`flutter_riverpod`)
- Navigation: GoRouter mit Anmelde-Weiterleitung
- API: `ApiClient` hängt das Bearer-Token an und wandelt Fehler in `ApiError` mit verständlichen Meldungen um
- Token: `flutter_secure_storage` (Keychain, Keystore, DPAPI, libsecret)
- Layout: untere Navigationsleiste unter 840 px Breite, Seitenleiste darüber

## Einrichtung

```bash
flutter pub get
flutter run --dart-define=API_BASE_URL=https://benconnect.cyou/api/v1
```

Die Standard-Basis-URL ist `https://benconnect.cyou/api/v1`. Für eine lokale Instanz `API_BASE_URL` überschreiben.

## Prüfen

```bash
dart format --set-exit-if-changed lib test
flutter analyze
flutter test
flutter build web --release
```

## Stand und Grenzen

- Enthalten: Anmeldung, Sitzungswiederherstellung, Abmeldung, Lerngruppen-Suche, Lernraum-Liste.
- Nicht enthalten: Registrierung, Passwort-Reset, Lerngruppen beitreten/verlassen, Buchungen, Nachrichten, Klassenbereich. Die API-Endpunkte dafür existieren; sie folgen in späteren Etappen.
- Plattformen: Web wurde gebaut. Android, iOS, macOS, Windows und Linux sind angelegt, aber in dieser Umgebung nicht gebaut oder getestet (fehlende SDKs bzw. Toolchains).
- Skeleton-Loading und Command Palette sind noch nicht umgesetzt.
