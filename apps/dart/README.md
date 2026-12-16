# BenConnect in Dart

Die aktive Website `https://benconnect.cyou` läuft mit diesem Dart-Webserver in Docker. Die öffentlichen Seiten übernehmen Inhalte und CSS der bisherigen Next.js-Seite. Anmeldung, Registrierung mit E-Mail-Code, Passwort-Reset, Dashboard, Lerngruppen, Schulen und Klassen, Raumpartner, Buchungen, Kalender, Administration, Partnerprofile und `/api/v1` verwenden das bestehende PostgreSQL-Schema. Ein separater Dart-Container versendet Buchungsbestätigungen aus der `BookingMail`-Outbox.

Der bisherige Next.js-Dienst bleibt auf `127.0.0.1:3001` als Rückfalloption gestartet. nginx leitet die Domain an den Dart-Webcontainer auf `127.0.0.1:31900` weiter. Der alte Next.js-Mailworker ist gestoppt und deaktiviert. Die Docker-Container heißen `benconnect-dart-web` und `benconnect-dart-booking-mail` und verwenden `--restart unless-stopped`.

## Lokal entwickeln

Dart SDK 3.14 oder neuer installieren und in `apps/dart` ausführen:

```sh
dart pub get
dart analyze
dart run bin/server.dart
```

Der Server hört standardmäßig auf `127.0.0.1:8080`. `PORT` und `HOST` ändern die Bindung. `DATABASE_URL`, `BETTER_AUTH_SECRET` und `APP_ORIGIN` sind für Anmeldung und Datenbankzugriffe erforderlich. Die Datenbank muss das aktuelle Prisma-Schema besitzen. `SMTP_HOST`, `SMTP_PORT`, `SMTP_USER`, `SMTP_PASSWORD` und `MAIL_FROM` konfigurieren E-Mails; Benutzername und Passwort können nur bei einem lokalen Test-SMTP-Sink entfallen. Registrierung benötigt `ENABLE_REGISTRATION=true` und `ENABLE_EMAIL_OTP=true`.

Der Mailworker wird mit denselben Datenbank-, Ursprung- und SMTP-Variablen gestartet:

```sh
dart run bin/worker.dart
```

## Docker

`docker compose up -d --build` startet eine öffentliche, nur lokale Vorschau unter `http://127.0.0.1:18082`. Ohne Datenbank- und SMTP-Variablen sind geschützte Funktionen dort nicht verfügbar. `compose.production.yaml` beschreibt Webserver und Mailworker mit Host-Netzwerk und dem lokalen PostgreSQL-Port. Es ist eine Vorlage; die aktuelle Produktivinstanz wurde als zwei Docker-Container gestartet.

`/api/health` prüft die Datenbankverbindung; `/health` prüft nur den Prozess. nginx gibt den Datenbankstatus öffentlich nicht frei. Die Texte in `web/content.json` wurden aus `apps/web/lib/content.ts` und `content-en.ts` übernommen und müssen bei Änderungen erneut abgeglichen werden.

Für einen Rückfall `proxy_pass` in `/etc/nginx/sites-available/benconnect-preview` wieder auf `http://127.0.0.1:3001` setzen, `nginx -t` ausführen und nginx neu laden. Die unveränderte Konfiguration liegt in `/etc/nginx/sites-available/benconnect-preview.before-dart-20261213`. Danach den Next.js-Mailworker wieder aktivieren und den Dart-Mailworker stoppen. Die Datenbank wird von beiden Implementierungen gemeinsam verwendet.

Die optionale Website-KI benötigt `WEBSITE_AI_URL` und `WEBSITE_AI_API_KEY`. Ohne diese Konfiguration meldet der API-Endpunkt `model_unavailable`; dies war auch beim zuletzt veröffentlichten Next.js-Build nicht freigeschaltet.

## Native Apps

Die [API für iOS und macOS](../../docs/native-api.md) verwendet widerrufbare Bearer-Sitzungen und stellt Profil, Lerngruppen, Räume, Buchungen, Schulen, Raumpartner und Verwaltung als JSON bereit. Die [OpenAPI-Spezifikation](../../docs/native-openapi.yaml) enthält die Endpunkte. Der Browser verwendet weiterhin Session-Cookies und die Origin-Prüfung.

## Klassenhomepages (in Entwicklung)

`/dashboard/classrooms` nutzt die vorhandene Schulmitgliedschaft. Nur von einer Schule freigeschaltete Lehrkräfte oder Schuladmins mit bestätigtem Konto können eine Homepage erstellen. Der neue Spitzname ist global eindeutig und bleibt in `ClassroomSlugHistory` dauerhaft für diese Klasse reserviert. Die öffentlichen Seiten werden anhand des exakten Hostnamens `spitzname.klassen.benconnect.cyou` aus der gemeinsamen Datenbank geladen.

Klassenmitglieder melden sich zuerst beim zentralen BenConnect an. Ein zweiminütiger Einmalcode und ein Browser-Status-Cookie übertragen die Anmeldung auf die Klassen-Subdomain. Dort wird eine eigene Host-Cookie-Sitzung angelegt. Lehrer können Nachrichten und Hausaufgaben veröffentlichen, freigeschaltete Schulkonten hinzufügen und Abgaben mit privaten Rückmeldungen bearbeiten. Schüler können Text sowie bis zu drei PDF-, PNG-, JPG- oder TXT-Dateien pro Hausaufgabe abgeben (jeweils maximal 10 MB). Dateien sind nur für den abgebenden Schüler und berechtigte Lehrkräfte seiner Klasse abrufbar. Öffentliche Abfragen liefern nur veröffentlichte öffentliche Inhalte.

Im Klassenbereich können Lehrkräfte die Homepage wie eine Pinnwand gestalten: Willkommen, Nachrichten und Hausaufgaben ein- oder ausblenden, die Karten per Ziehen oder Tasten anordnen und eigene Textkarten ergänzen. Schüler können die Pinnwand ansehen, aber nicht bearbeiten.

Die SQL-Migration und das Prisma-Modell liegen zusammen unter `packages/core/prisma`. Der Nginx-Serverblock aus `infrastructure/nginx/classrooms.conf` ist seit dem 16. Dezember 2026 für `*.klassen.benconnect.cyou` aktiv und verwendet das gemeinsame Wildcard-Zertifikat. Der im Projektauftrag beschriebene Funktionsumfang ist weiterhin nur teilweise umgesetzt.

## Lehrer werden

Auf `/lehrer` können angemeldete Konten mit bestätigter E-Mail eine Bewerbung für eine bestehende Schule einreichen. Ein BenConnect-Admin prüft sie unter `/admin/teachers`. Erst seine Freigabe erstellt oder aktualisiert die Schulmitgliedschaft mit der Rolle `TEACHER`; vorhandene `ADMIN`-Rollen bleiben erhalten. Danach erscheint die Schule unter `/dashboard/classrooms` zum Erstellen einer Klassenhomepage. Eine E-Mail-Adresse allein löst keine Freigabe aus. Die Startseite verlinkt auf `/lehrer` und den bestehenden Tutor-Antrag unter `/Tutor`.
