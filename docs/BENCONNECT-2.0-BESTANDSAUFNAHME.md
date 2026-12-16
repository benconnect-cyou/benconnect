# BenConnect 2.0 · Bestandsaufnahme und Modernisierungsplan

Stand: 16. Dezember 2026. Grundlage: Repository-Stand `main` (Commit `8b40046`) plus unkommittierte Arbeitskopie. Diese Datei ist der erste Schritt des Rebuild-Auftrags. Sie ersetzt keine Umsetzung.

## 1. Ist-Zustand

| Bereich | Befund |
| --- | --- |
| Produktive Web-App | Dart-Server in `apps/dart` (ca. 6.000 Zeilen Dart, server-gerenderte HTML-Seiten, PostgreSQL). Läuft als Docker-Container `benconnect-dart-web` auf `127.0.0.1:31900`. |
| Altes Web-Frontend | Next.js-App in `apps/web` (58 TS/TSX-Dateien, Seiten, API-Route `api/v1`). Läuft als Rückfall auf `127.0.0.1:3001`. |
| Worker | `apps/worker` (Node.js, eine TS-Datei). Der Mailworker läuft im Dart-Container `benconnect-dart-booking-mail`. |
| Datenbank | Prisma-Schema in `packages/core` mit 34 Modellen und 19 Migrationen. Die Dart-Seite nutzt dasselbe Schema über SQL. |
| Flutter-App | **Im Repository nicht vorhanden.** Commits erwähnen Flutter-Clients und eine native API für iOS und macOS (`docs/native-openapi.yaml`). Ob es einen Client außerhalb des Repositorys gibt, ist ungeklärt. |
| Arbeitskopie | 36 geänderte oder neue Einträge, darunter `classrooms.dart`, `teachers.dart` und sechs Migrationen. Diese Arbeit ist nicht committet. |

### Vorhandene Module (belegt)

- Lerngruppen mit Nachrichten (`LearningGroup`, `GroupMessage`, `GroupMember`)
- Lernräume, Anbieter, Buchungen, Verfügbarkeit, Kalender, Buchungs-E-Mails
- Schulen, Schulklassen, Schulanträge
- Klassenhomepages mit Ankündigungen, Hausaufgaben, Abgaben, Dateien, Pinnwand (`Classroom*`)
- Lehrkraft-Bewerbungen, Tutorenbewerbungen, Tutor-Wallet (`TutorWallet`)
- Partner-Bewerbungen, Partnerprofile und Logos
- Website-Generierung mit KI (`WebsiteGeneration`)
- Administration, Sitzungen, Konten mit E-Mail-Verifizierung, Passwort-Reset
- Native API (`/api/v1`, OpenAPI in `docs/`)

### Im Auftrag genannt, aber nicht vorhanden

Diese Punkte finden sich im Repository nicht oder nur als Erwähnung:

- Tutorenpunkte, Umfragen, Benachrichtigungszentrum, Support-Tickets (nur Erwähnungen des Wortes "Support")
- Untis, WebUntis, Stundenplan
- Eltern- und Erziehungsberechtigten-Rolle, Einwilligungsversionen für Minderjährige
- Zwei-Faktor-Authentifizierung und Passkeys
- Kontolöschung und Datenexport als eigenständige Funktion (nur vereinzelte Treffer)
- Feature Flags und Änderungsverlauf im Admin-Bereich
- Coding Studio und BenCode (nur 4 Dateien mit Erwähnungen, kein eigenständiges Modul)
- Zoom: nur Erwähnungen, keine Integration

## 2. Architektur-Befund

1. **Zwei parallele Web-Stacks.** Next.js und Dart implementieren dieselben Seiten. Vor einem Umbau muss festgelegt werden, welcher Stack bleibt. Der Dart-Stack ist der aktive Produktivstack.
2. **Schema-Doppelung.** Prisma und Dart-SQL greifen auf dieselben Tabellen zu. Jede Schemaänderung muss in beiden Welten geprüft werden.
3. **Keine Flutter-App im Repository.** Der Auftrag verlangt eine Flutter-App mit Riverpod, GoRouter und Dio. Das ist ein eigenes Projekt, das noch angelegt werden müsste.
4. **Sicherheit.** Die Klassenhomepage-Routen und der Zugriff auf Abgaben sind bereits eingebaut. Eine vollständige Prüfung der Berechtigungen, CSRF-Schutz, CSP und Rate Limiting steht noch aus.
5. **Große Arbeitskopie.** Mehr als 30 unkommittierte Änderungen müssen vor einem Rebuild in einen Commit oder Branch überführt werden. Sonst ist unklar, welcher Stand verglichen wird.

## 3. Vorschlag für die Etappen

Jede Etappe wird einzeln umgesetzt, getestet und kann zurückgerollt werden.

1. **Stabilisieren.** Arbeitskopie committen, Branch `rebuild/benconnect-2.0` anlegen, Datenbank-Backup prüfen, Tests grün bekommen.
2. **Design-System.** Gemeinsame Komponenten und Tokens für Dart-Seiten (Hell/Dunkel, Navigation, Formulare, Dialoge). Teilweise umgesetzt in `apps/dart/web/style.css`.
3. **Sicherheitsbasis.** Rollenmodell, Rate Limiting, CSP, sichere Cookies, Upload-Prüfung, Audit-Log. Vor jeder Modulerweiterung.
4. **Fehlende Module.** Nur nach Freigabe, da sie fachliche Entscheidungen brauchen (Elternrolle, Untis, Zoom, Tutorenpunkte).
5. **Flutter-App.** Eigenes Projekt, angebunden an die native API.
6. **Infrastruktur.** Staging, CI, Backups, Monitoring.

## 4. Offene Entscheidungen

- Welcher Web-Stack bleibt langfristig: Dart oder Next.js?
- Existiert der Flutter-Client, und wo liegt er?
- Sollen fehlende Module (Eltern, Untis, Zoom, Tutorenpunkte, Umfragen, Support-Tickets) gebaut werden oder nur dokumentiert bleiben?
- Darf die Arbeitskopie in einen Branch committet werden?
- Welche Anforderungen aus dem Auftrag an Altersabfrage und Einwilligung gelten rechtlich? Das braucht eine juristische Prüfung.

Nicht umgesetzt in dieser Stufe: Keine Änderung an Produktionsdiensten, DNS oder Datenbank.

## 5. Umsetzungsstand

| Etappe | Stand | Nachweis |
| --- | --- | --- |
| 1 Stabilisieren | Erledigt | Branch `rebuild/benconnect-2.0`, Commits `333583f`, `7052675` |
| 2 Design-System | Teilweise | Globale Designschicht in `apps/dart/web/style.css`, Dashboard und Klassenhomepage gestaltet, Hell/Dunkel per Systemeinstellung. Kein Skeleton-Loading, keine Command Palette, keine Benachrichtigungszentrale. |
| 3 Sicherheitsbasis | Großteils vorhanden, geprüft | Origin-Prüfung für POST, `__Host-`/`Secure`/`HttpOnly`-Cookies, Anmelde- und Ratenlimits je Pfad, CSP, HSTS und `nosniff` in nginx. Offen: Ratenlimits sind im Speicher und gelten je Prozess; keine Zwei-Faktor-Anmeldung. |
| 4 Fehlende Module | Teilweise | Datenexport (DSGVO Art. 20) unter `/dashboard/settings/export`, Abfragen gegen die Produktionsdatenbank nur mit leeren Ergebnismengen geprüft. Nicht umgesetzt: Kontolöschung, Eltern-Rolle, Untis, Zoom, Tutorenpunkte, Umfragen, Support-Tickets. Diese brauchen fachliche und rechtliche Entscheidungen. |
| 5 Flutter-App | Grundgerüst | `apps/app`: Riverpod, GoRouter, Dio, Secure Storage, Anmeldung, Lerngruppen, Räume. `flutter test` (8 Tests), `flutter analyze` und `flutter build web` bestanden. Andere Plattformen nicht gebaut. |
| 6 Infrastruktur und CI | Erweitert | Dart-Tests und ein Flutter-Job in `.github/workflows/ci.yaml`. Rollback-Container bleiben für jeden Deploy erhalten. Noch offen: Staging-Umgebung, Monitoring-Ausbau, Backup-Test. |

Nicht verändert: DNS, Datenbankschema (keine neue Migration in dieser Runde), produktive Daten.
