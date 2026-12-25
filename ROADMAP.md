# Roadmap

### Dart-Migration · 12. Dezember 2026

- Ein eigenständiger Dart-Server unter `apps/dart` rendert die Startseite und einfache öffentliche Informationsseiten auf Deutsch und Englisch. Geschützte Bereiche und APIs melden HTTP 503, bis ihre Logik portiert und geprüft wurde.
- `dart analyze apps/dart` meldete keine Probleme. Lokale HTTP-Prüfungen ergaben 200 für Startseite, `/features`, `/health` und Stylesheet, 404 für unbekannte Seiten sowie 503 für `/dashboard`.
- Die Migration ist noch nicht abgeschlossen. Die bestehende Next.js-Anwendung bleibt für Konten, Buchungen, Schulen, Partnerportal und APIs erforderlich. Der Dart-Server wurde nicht bereitgestellt.

1. Repository, pnpm-Workspace, Versionsbasis und Dokumentation.
2. PostgreSQL-Migration, Redis, Compose, Readiness und CI.
3. Design-Tokens, responsive Navigation und Systemfarbschema.
4. Öffentliche Seiten, zweisprachige Inhaltsstruktur, SEO und Rechtsprüfungshinweise.
5. Verifizierte Konten, Sitzungen, Passwort-Wiederherstellung, danach Einwilligungen, Passkeys und 2FA.
6. Dashboard und Lerngruppen, danach Lernpartner mit Freigaben und Moderation.
7. Interne kostenlose Reservierungen, anschließend Öffnungszeiten, Aufsicht, Gruppen und Genehmigungen.
8. Partnerportal, später externe API, Sandbox, OAuth und Webhooks.
9. Aufgaben, Kalender, Nachrichten und Benachrichtigungen.
10. Schulverwaltung, Berechtigungen, Moderation, Support und CMS.
11. Statushistorie, Kennzahlen und Betriebsüberwachung.
12. Integration, End-to-End, Sicherheits-, Performance- und Barrierefreiheitsprüfungen.
13. Staging, Backup-/Restore-Übung und Freigabe für einen späteren Produktionsbetrieb.

Siehe unten für den tatsächlich erreichten Stand.

## Stand 0.1.0 · 26. November 2026

| Phase | Implementiert | Offen |
|---|---|---|
| 1–2 | Git, pnpm-Workspace, Architektur, Sicherheits- und Betriebsdokumentation, Prisma-Schema und initiale PostgreSQL-Migration, Redis-Container, Readiness | Paketinstallation, Lockdatei, Prisma-Schemaverifikation, Migrationstest, Redis-Einbindung |
| 3–4 | Design-Tokens, responsive Oberflächen, Systemfarbschema, öffentliche Seiten, rechtliche Prüfhinweise, Sitemap und Robots | Englisch und Sprachwechsel, vollständige Barrierefreiheitsprüfung, Motion/shadcn-Komponenten, Kontaktkanal, Inhaltsverwaltung |
| 5 | Better-Auth-Anbindung mit Argon2id, E-Mail-Verifizierung, Passwortwechsel/-reset und Sitzungsverwaltung | Auth-E2E, Profile, Passkeys, TOTP, Wiederherstellungscodes, Ereignisse, Einwilligungen, Löschung und Export |
| 6 | Dashboard mit Datenbankabfragen, Gruppensuche, Erstellen, Bearbeiten, Löschen, Beitreten und Verlassen | Erweiterte Gruppenrechte, Anfragen, Einladungen, Matching sowie Lernpartner und Freigaben |
| 7–8 | Interne Einzelreservierungen, freigegebene Zeitfenster, Teilnehmerlimit, Transaktionsschutz, eindeutige Buchungsnummer, Bestätigung im Dashboard, E-Mail-Outbox, Kalendereintrag, Stornierung, geschützte Partnerprüfung und einfache Raumverwaltung | End-to-End-Nachweis mit SMTP, Karten, Gruppenbuchungen, Aufsichts- und Altersprüfung, Genehmigungen, Wartelisten, Wiederholung, Partner-Onboarding, externe Adapter/OAuth/Webhooks/Sandbox |
| 9–10 | Buchungskalender als Terminliste und ICS-Export | Kalenderansichten, Aufgaben, Nachrichten und WebSockets, Benachrichtigungszentrale, Schulen, Rollenverwaltung, Admin, Support und Moderation |
| 11 | Aktuelle Datenbankprobe, Prometheus-Scrape und Grafana-Datenquelle | Monitoring der übrigen Dienste, Historie, Vorfälle, Worker- und SMTP-Signale |
| 12–13 | Unit-, Integrations- und Browser-Testquellen, GitHub Actions, Docker-/nginx-Konfiguration sowie Skripte für Datenbanksicherung und Wiederherstellung | Build-, Installations-, Sicherheits-, Deployment- und Restore-Nachweis, Lockdatei, vollständige Betriebsfreigabe und Backup-Automatisierung |

### Tatsächlich ausgeführte Prüfungen

- TypeScript-Syntax und lokale Imports ohne generierten Prisma-Client mit Babel geprüft. JSON und YAML wurden geparst. Shell-Syntax für Installations-, Backup- und Wiederherstellungsskripte wurde geprüft.
- Sieben direkte Laufzeitassertionen für Berliner Sommerzeit, UTC-Zeitpunkte, ICS-Kodierung und Zeilenfaltung bestanden.
- Node.js 24 und pnpm 10.32.1 lokal eingerichtet, Lockdatei erzeugt und Abhängigkeiten installiert. Prisma-Client generiert und die initiale Migration auf einer isolierten PostgreSQL-17-Instanz angewendet.
- Typecheck, ESLint und Next-Build bestanden. Vitest meldete fünf bestandene Tests einschließlich des Buchungsintegrationstests für konkurrierende Zugriffe, Idempotenz, Berechtigungen und Stornierung.
- Die lokale Startseite und `/api/health` lieferten HTTP 200. Der Datenbankstatus war bereit.
- Beide Playwright-Tests bestanden bei vorgewärmtem Entwicklungsserver. Beim ersten Durchlauf mit funktionsfähigem Chromium lief die Prüfung der öffentlichen Navigation in ein Timeout.
- Der Abhängigkeitsaudit meldete 30 Schwachstellen, darunter acht mit hoher und eine mit kritischer Schwere. SMTP und Compose wurden in diesem Lauf nicht geprüft.
- Die Registrierung bleibt bis zur Freigabe standardmäßig geschlossen. Das Buchungsportal ist auf direkt verwaltete Räume ohne zusätzliche Freigabe oder Aufsicht begrenzt. Der SMTP-Worker verwendet wiederholbare Zustellung mit deterministischer Message-ID. Eine doppelte E-Mail bleibt möglich, falls SMTP die Nachricht annimmt, bevor der Worker den Versandstatus speichert.

### Öffentliche Vorschau · 26. November 2026

- `https://benconnect.cyou` liefert die Vorschau über Cloudflare und nginx aus. Der erneute Next-Build und die Migration einer separaten, leeren Vorschau-Datenbank waren erfolgreich.
- Über die öffentliche Domain wurden Startseite, Funktionsseite, Über-Seite und Impressum mit HTTP 200 geprüft. Das Dashboard verlangt eine Anmeldung. Die Statusseite sowie die Endpunkte für Healthcheck und Metriken liefern öffentlich HTTP 404.
- Die Vorschau hat geschlossene Registrierung und sendet `X-Robots-Tag: noindex, nofollow`. Cloudflare verwendet für den Ursprung Full mit einem selbstsignierten Zertifikat. Die öffentliche HTTPS-Verbindung wurde geprüft. Neustart und SMTP wurden für diese Instanz nicht getestet.

### Administration der Vorschau · 26. November 2026

- Systemweite Admin-Rolle mit geschützter Verwaltung für Konten, Rollen, Sitzungen, Lerngruppen, Raumpartner, Räume und Stornierungen. Die Rolle ist für bestehende und neue Standardkonten standardmäßig deaktiviert. Die Migration wurde auf der lokalen Test- und der Vorschau-Datenbank angewendet.
- Typecheck, ESLint, Next-Build und alle fünf Vitest-Tests bestanden. Chromium bestätigte am HTTPS-Ursprung den Gastschutz, die Admin-Anmeldung, das Anlegen eines synthetischen Kontos und die wirksame Vergabe und Entziehung von Adminrechten. Das Prüfkonto und die Testsitzung wurden entfernt.
- Der erneute Abhängigkeitsaudit meldete weiterhin 30 Schwachstellen, darunter acht hohe und eine kritische.

### Anmeldung über die öffentliche Domain

- nginx leitet `www.benconnect.cyou` per HTTP 308 auf die konfigurierte Anmeldedomain `benconnect.cyou` weiter. nginx-Konfiguration und öffentliche Weiterleitung wurden geprüft.
- Chromium bestätigte Anmeldung, Zugriff aufs Dashboard und die Verwaltung, fortbestehende Sitzung nach Neuladen sowie Abmeldung über die öffentliche Domain. Der Ablauf wurde auch mit Einstieg über `www` geprüft.

- Die Hauptnavigation zeigt bei bestätigter Sitzung „Dashboard“. Ein direkter Aufruf von `/login` führt angemeldete Konten zum Dashboard. Gastnavigation, Anmeldung, Neuladen, direkter Login-Aufruf und Abmeldung wurden in Chromium auf der öffentlichen Domain geprüft.
- Typecheck, ESLint, Next-Build, fünf Vitest-Tests und zwei öffentliche Playwright-Tests bestanden. Der Abhängigkeitsaudit meldete weiterhin 30 Schwachstellen, darunter eine kritische.

### Freigabevorbereitung · 27. November 2026

- Die aktualisierte Lockdatei löst die zuvor gemeldeten Paketbefunde auf. Typecheck, ESLint, fünf Vitest-Tests und der Build ohne Laufzeitgeheimnisse bestanden. Der pnpm-Audit meldete null bekannte Schwachstellen.
- Das isolierte Compose-Projekt startete PostgreSQL, Redis, Web und Worker. Beide Migrationen liefen erfolgreich. Die Sicherung wurde mit age verschlüsselt und in eine separate Datenbank zurückgespielt. Prüfsumme, synthetische Buchung, Kalendereintrag und Migrationshistorie wurden bestätigt.
- Zwei öffentliche Playwright-Tests bestanden. Der automatisierte mobile axe-Test meldete nach der Korrektur der Linkdarstellung keine Verstöße auf Startseite, Funktionsseite, Login und Registrierung. Eine vollständige Barrierefreiheitsprüfung steht aus.
- In der isolierten Anwendung bestätigte der TLS-SMTP-Test Verifizierung, Passwort-Reset, Buchungsbestätigung durch den Worker, Kalender, Stornierung und Zugriffstrennung zwischen zwei Raumpartnern.
- Die alternative Selbstregistrierung mit E-Mail-Code wurde mit einem isolierten SMTP-Postfach im Browser geprüft. Regulärer Passwort-Login, falscher Code und Wiederverwendung des Codes wurden abgewiesen. Die erneute Anmeldung mit neuem Code funktionierte. Öffentliche Registrierung und Code-Login wurden nach bestätigtem Empfang einer SMTP-Testmail aktiviert.
- Auf beiden Hostnamen ist ein Let's-Encrypt-Ursprungszertifikat aktiv. Der Erneuerungstest und Cloudflares hostnamebezogene Full-(strict)-Regel wurden geprüft. nginx übernimmt die Client-IP nur von den veröffentlichten Cloudflare-Netzen.
- Cloudflare Email Sending ist für die Domain eingerichtet. TLS zum SMTP-Endpunkt wurde bestätigt. SMTP-Anmeldung und Testversand mit dem korrigierten Token waren erfolgreich. Der Empfang der Testmail wurde bestätigt. Danach lieferten das öffentliche Registrierungsformular und die Sitzungs-API erfolgreiche Antworten.

### Registrierung, Passwort-Anmeldung und Buchungsmails

- Der sechsstellige Code dient der E-Mail-Bestätigung bei der Registrierung. Beim Bestätigen wird das Passwort gesetzt. Im isolierten Browser-Test wurden ein falscher und ein bereits verwendeter Code, ein zuvor unbestätigtes Passwort und der deaktivierte Code-Login abgewiesen. Die Anmeldung mit dem neu gesetzten Passwort war erfolgreich.
- Registrierung mit Code und Anmeldung mit Passwort wurden auf der öffentlichen Domain geprüft. Der Buchungsmail-Worker ist mit dem bestätigten Cloudflare-SMTP-Zugang gestartet. Sein Versand wurde zuvor mit isolierten Buchungen und einem SMTP-Testpostfach geprüft.
- Typecheck, ESLint, Build, fünf Vitest-Tests und der Abhängigkeitsaudit bestanden.

### Sichtbarkeit freigegebener Zeitfenster

- Das Partnerportal zeigt kommende freigegebene Zeiten direkt am Raum. Die Raumsuche zeigt auch Termine ab dem sechsten Zeitfenster. Nach der Freigabe werden beide Ansichten aktualisiert.
- Der isolierte Browser-Test bestätigte die Freigabe per Formular, das sechste Zeitfenster im Partnerportal und in der Raumsuche sowie den gesperrten Partnerzugriff für ein reguläres Konto. Typecheck, ESLint, Next-Build und fünf Vitest-Tests bestanden. Der Abhängigkeitsaudit meldete keine bekannten Schwachstellen. Die öffentliche Startseite lieferte nach dem Neustart HTTP 200.

### Schulmandanten und Raumpartneranträge

- Die Systemadministration kann Schulen anlegen und Schuladmin-Rechte vergeben oder entziehen. Schuladmins verwalten Mitglieder und schulinterne Lerngruppen. Normale Konten sehen ihre eigenen Schulen. Gruppen ohne Schulzuordnung behalten ihre bisherigen Zugriffsregeln.
- Verifizierte Konten können Raumpartneranträge einreichen und deren Status abrufen. Die Systemadministration kann Anträge ablehnen oder in einer Transaktion genehmigen und dabei die verifizierte Einrichtung und Mitgliedschaft anlegen.
- Die Migration lief auf der isolierten Testdatenbank und auf der Vorschau. Typecheck, ESLint, Next-Build und sechs Vitest-Tests bestanden. Der Audit meldete keine bekannten Schwachstellen. Der Browser-Test mit zwei Schulmandanten bestätigte Anlegen, Mitgliederverwaltung, schulinterne Gruppen, die Sperre für fremde Schulen, den Zugriffsentzug sowie Partnerantrag und Freigabe. Die öffentlichen Einstiegspunkte und der Anmeldeschutz waren nach Deployment erreichbar.

### Inhalte der öffentlichen Seiten

- Öffentliche Infoseiten, Hilfe, Neuigkeiten, Hinweise zur Nutzung und Changelog wurden mit den derzeit verfügbaren Funktionen ergänzt. Die Kontaktseite verweist auf die Bereiche in BenConnect. Datenschutzinhalte beschreiben bestätigte Verarbeitungsvorgänge. Freigegebene Betreiberangaben und abschließende Rechtstexte stehen aus.
- Typecheck, ESLint, Build und sechs Vitest-Tests bestanden. Der Abhängigkeitsaudit meldete keine bekannten Schwachstellen. Die mobile axe-Prüfung auf neun öffentlichen Seiten meldete keine automatisiert erkannten Verstöße und keinen horizontalen Überlauf.

### Schulkonten · 29. November 2026

- Schuladmins können ein unbestätigtes Konto für die eigene Schule vorbereiten. Die Person fordert den E-Mail-Code auf der Registrierungsseite an und setzt selbst ein Passwort. Ein neues Schulkonto erhält ausschließlich die Mitgliedsrolle. Vorhandene bestätigte Konten lassen sich über die Mitgliederverwaltung zuordnen.
- Der isolierte Browser-Test bestätigte das Anlegen durch einen Schuladmin, die ausstehende E-Mail-Bestätigung, den Code per Test-SMTP, das Passwortsetzen und die Anmeldung mit Schulmitgliedschaft. Typecheck, ESLint, Build und sechs Vitest-Tests bestanden. Der Paketaudit meldete keine bekannten Schwachstellen. Die öffentliche Registrierungsseite wurde nach Deployment geprüft.

### Klassen und Lehrkraftrolle · 29. November 2026

- Schuladmins können bestätigte Schulmitglieder als Lehrkräfte einsetzen und Klassen an andere Lehrkräfte derselben Schule übertragen. Lehrkräfte verwalten ihre eigenen Klassen. Sie können Schulmitglieder zuordnen und neue Konten vorbereiten, die bei E-Mail-Bestätigung und Passwortsetzung automatisch zur Klasse gehören. Klassenmitglieder sehen ihre Klassen ohne Zugriff auf die Mitgliederliste.
- Die Migration lief in der isolierten Datenbank und in der Vorschau. Der Browser-Test bestätigte Rollenvergabe, Klassenerstellung, die Sperre eines Schreibzugriffs auf eine fremde Klasse, E-Mail-Bestätigung und die Schüleransicht. Ein Datenbanktest bestätigte die Mandantengrenze für Klassenzuordnungen. Typecheck, ESLint, Build und sieben Vitest-Tests bestanden. Der Abhängigkeitsaudit meldete keine bekannten Schwachstellen. Der öffentliche Anmeldeschutz wurde nach Deployment geprüft.

### Schulanträge · 29. November 2026

- Verifizierte Konten können einen Schulbereich beantragen und ihren Status sehen. Nach einer Ablehnung ist eine erneute Einreichung möglich. Die Administration genehmigt Anträge und legt dabei Schule und Schuladmin-Zuordnung gemeinsam an.
- Die Migration lief in der isolierten Datenbank und in der Vorschau. Der isolierte Browser-Test bestätigte Antragsstellung, Zugriffsschutz, Ablehnung, erneute Einreichung und Genehmigung mit Zugriff auf die Schulverwaltung. Typecheck, ESLint, Build und sieben Vitest-Tests bestanden. Der Abhängigkeitsaudit meldete keine bekannten Schwachstellen. Der öffentliche Einstieg und Anmeldeschutz wurden nach Deployment geprüft.

### Reservierungsformular · 29. November 2026

- Das Formular berechnet das Ende aus Beginn und Dauer in Berliner Zeit. Zu kurze Zeitfenster werden in der Raumsuche ausgeblendet und können nicht neu freigegeben werden. Die serverseitigen Buchungsregeln bleiben aktiv.
- Der isolierte Browser-Test bestätigte einen Tageswechsel und die korrekten gespeicherten Buchungszeiten. Typecheck, ESLint, Build und sieben Vitest-Tests bestanden. Der Audit meldete keine bekannten Schwachstellen.

### Auswahl von Buchungszeitfenstern

- Das Reservierungsformular bietet ein Dropdown mit freigegebenen Zeitfenstern. Bei der Auswahl werden Beginn und passende Dauer vorausgefüllt. Beginn und Ende werden beim Absenden gegen das ausgewählte Fenster geprüft.
- Der isolierte Browser-Test bestätigte den Wechsel zwischen zwei Fenstern, die automatisch angepasste Dauer und die gespeicherte Buchung über Mitternacht. Typecheck, ESLint, Build und sieben Vitest-Tests bestanden. Der Audit meldete keine bekannten Schwachstellen.

### Eindeutige Uhrzeiten bei der Buchung

- Das Reservierungsformular zeigt die Startzeit im 24-Stunden-Format und zeigt Beginn und Ende vor dem Absenden in Berliner Zeit. Der isolierte Browser-Test bestätigte die Anzeige von 00:20 Uhr und die gespeicherte Buchung von 12:20 bis 14:20 Uhr. Typecheck, ESLint, Build und sieben Vitest-Tests bestanden. Der Audit meldete keine bekannten Schwachstellen.

### Namen ändern · 29. November 2026

- Konten können den eigenen Anzeigenamen in den Einstellungen ändern. Raumpartner können Räume ihrer Einrichtung umbenennen. Die Systemverwaltung bietet Anzeigename, Schulname, Klassenname, Raumname und den Namen der Raumpartnereinrichtung zur Bearbeitung an. Gruppen, Schulen und Klassen verwenden weiterhin ihre rollenbezogenen Bearbeitungsfunktionen.
- Der isolierte Browser-Test bestätigte Anzeigenamen, Raumname, Sichtbarkeit des neuen Namens in der Raumsuche, abgewiesenen Fremdzugriff und den Einrichtungsnamen. Typecheck, ESLint, Build und sieben Vitest-Tests bestanden. Der Paketaudit meldete keine bekannten Schwachstellen.

### Hauptnavigation

- Die obere Navigation verwendet beschriftete Buttons mit Icons, einem sichtbaren aktiven Zustand und einer hervorgehobenen Kontoaktion. Der Browser-Test auf der öffentlichen Domain bestätigte Navigation, Touch-Zielgrößen und die Darstellung ohne horizontalen Überlauf bei 320, 390 und 1280 Pixeln in hellem und dunklem Farbschema. Der automatisierte axe-Test im Header meldete keine Verstöße. Typecheck, ESLint, Build und sieben Vitest-Tests bestanden. Der Paketaudit meldete keine bekannten Schwachstellen.

### Öffentliche Partnerprofile

- Die Verwaltung kann Partnerprofile mit Name, Kurzbeschreibung, HTTPS-Website und optionalem Logo anlegen, bearbeiten, veröffentlichen und ausblenden. Uploads werden auf PNG, JPEG oder WebP sowie Dateigröße und Pixelzahl geprüft und ohne Originalmetadaten als WebP gespeichert. Ausgeblendete Profile und Logos bleiben vor öffentlichem Zugriff geschützt.
- Die Migration lief in der isolierten Datenbank und der Vorschau. Der isolierte Browser-Test bestätigte Adminschutz, Abweisung einer ungültigen Datei, Upload, Veröffentlichung und erneutes Ausblenden. Typecheck, ESLint, Build, sieben Vitest-Tests und nginx-Konfigurationsprüfung bestanden. Der Abhängigkeitsaudit meldete keine bekannten Schwachstellen. Die öffentliche Partnerseite und der Anmeldeschutz wurden nach Deployment geprüft.

### Reihenfolge der Partnerprofile

- Partnerprofile werden in der Verwaltung und öffentlich nach der einstellbaren Reihenfolge angezeigt. Bei gleicher Zahl entscheidet der Name. Die Migration lief in der isolierten Testdatenbank und der Vorschau.
- Der isolierte Browser-Test bestätigte die Änderung der öffentlichen Reihenfolge über die Verwaltung. Typecheck, ESLint, Build und sieben Vitest-Tests bestanden. Der Paketaudit meldete keine bekannten Schwachstellen. Die öffentliche Partnerseite lieferte nach Deployment HTTP 200.

### KI-Schnittstelle für Website-Entwürfe · 10. Dezember 2026

- Jedes verifizierte Konto kann sich über die API selbst als Tutor registrieren und startet mit 0 Punkten. Ein erfolgreicher HTML-Entwurf kostet einen Punkt. BenConnect erstattet den Punkt bei einem Modellfehler und gibt bei der nächsten Generierung abgelaufene Reservierungen frei.
- Die SQL-Migrationen wurden in einer isolierten PostgreSQL-Datenbank angewendet. Die Aktualisierung auf 0 Startpunkte hat ein bestehendes Testguthaben unverändert übernommen. Typecheck, ESLint, Produktionsbuild und alle 10 Vitest-Tests einschließlich Datenbanktests bestanden. Die Tests bestätigten Selbstregistrierung, 0 Startpunkte auch bei paralleler Registrierung, Sperre des Modellaufrufs bei leerem Guthaben, Sitzungs- und Origin-Prüfung, Kontotrennung, einmalige Abbuchung und Rückerstattung. Der HTTPS-Modelldienst wurde simuliert.
- Der Schemaabgleich meldete ausschließlich drei bestehende Fremdschlüsselabweichungen in `Room` und `RoomBooking`. Der vollständige Abhängigkeitsaudit meldete vier Befunde, davon drei im Produktionsbaum zu `cross-spawn` (ein kritischer, zwei hohe) und einen niedrigen Befund zu `minimatch` im Entwicklungsbaum.

### Nächster überprüfbarer Meilenstein

Die noch offenen produktiven Freigabepunkte in `DEPLOYMENT.md` und `PRIVACY.md` abschließen.

### Sprachwechsel · 11. Dezember 2026

- Der Globus rechts oben wechselt zwischen Deutsch und Englisch und speichert die Auswahl im Browser. Übersetzt sind die öffentliche Navigation, Startseite, Infoseiten, Kontoformulare und die Dashboard-Übersicht. Detailseiten in den geschützten Bereichen und E-Mails verwenden weiterhin Deutsch.
- Typecheck, ESLint, Build und zehn Tests nach Migration der isolierten Testdatenbank bestanden. Der Browser-Test bestätigte den Wechsel in beide Richtungen, die englische Anmeldemaske und das Wiederherstellen der Sprache nach Neuladen. Derselbe Test bestand auf der öffentlichen Domain.
- Der Abhängigkeitsaudit meldete vier Befunde, darunter einen kritischen. Für die Veröffentlichung wurde ein separater Build ohne die noch nicht bereitgestellte Tutor-API erstellt.

### Dashboard-Navigation

- Seitenleiste und Schnellzugriffe in der Dashboard-Übersicht verwenden Buttons mit Icons. Der aktuelle Bereich ist in der Seitenleiste markiert.
- Der isolierte Browser-Test bestätigte Navigation und Zielgrößen auf Mobilgerät und Desktop. Typecheck, ESLint, Build und zehn Tests bestanden. Der Abhängigkeitsaudit meldete vier Befunde, darunter einen kritischen.

### Sprache der E-Mails

- Bestätigungscodes, Bestätigungslinks und Passwort-Reset-Mails verwenden die Sprache der Website beim Anfordern. Buchungsbestätigungen speichern die Sprache beim Buchen in der Versandwarteschlange. Ältere Einträge erhalten Deutsch als Standard.
- Typecheck, ESLint, Build und zehn Tests bestanden. Das isolierte SMTP-Postfach bestätigte englischen Bestätigungscode, Buchungsbestätigung und Passwort-Reset. Die Migration lief in der Testdatenbank und auf der Vorschau. Webdienst und Buchungsmail-Worker liefen nach dem Neustart. Der Paketaudit meldete vier Befunde, darunter einen kritischen.

### Englische Dashboard- und Raumportal-Seiten

- Der Sprachschalter gilt für das Raumportal, Lerngruppen, Einstellungen, Kalender, Buchungen, Lernräume und „Meine Schulen“ einschließlich Schul- und Klassenverwaltung. Zeiten werden in der Zeitzone Europe/Berlin angezeigt.
- Typecheck, ESLint, Produktionsbuild und alle zehn Tests mit isolierten Daten bestanden. Ein angemeldeter Browser-Test bestätigte die Dashboard-Seiten, eine englische Testbuchung, den englischen Kalenderexport, das Raumportal und den Rückwechsel zu Deutsch.
- Der Abhängigkeitsaudit meldete einen kritischen, zwei hohe und einen niedrigen Befund. Der veröffentlichte Build wurde lokal über den Bereitschaftsendpunkt geprüft. Die öffentliche Startseite lieferte nach der Veröffentlichung die englische Fassung.

### Dart-Migration der aktiven Next.js-Seite · 13. Dezember 2026

- Die aktive Next.js-Seite unter `benconnect.cyou` bleibt online. Der versehentliche Wechsel auf die ältere Flutter-Anwendung wurde zurückgenommen; deren Docker-Stack ist gestoppt. Das GitHub-Repository `benconnect-cyou/benconnect` bleibt auf seinem ursprünglichen Hauptstand.
- Eine lokale Dart-Vorschau unter `apps/dart` rendert die Startseite mit den bestehenden Designregeln und öffentliche Informationsseiten mit den vorhandenen deutschen und englischen Texten. Der visuelle Vergleich der Startseite zeigte das gleiche Layout; Link- und Symbolabstände wurden angepasst. `dart analyze` meldete keine Probleme.
- Der Docker-Build der Vorschau war erfolgreich. Der Container antwortete auf `/health` und `/features` mit HTTP 200; `/login` antwortet bewusst mit HTTP 503. Die Vorschau ist nur auf `127.0.0.1:18082` erreichbar.
- Vor einer Umschaltung fehlen weiterhin die Portierung von Anmeldung und bestehenden Sitzungen, PostgreSQL-Zugriffen, Dashboard, Lerngruppen, Schulen, Raumpartnern, Buchungen, E-Mails und APIs. Dynamische Partnerprofile und die Datenbankstatusanzeige sind ebenfalls noch offen. Berechtigungen und Buchungsstatus müssen serverseitig unverändert geschützt bleiben. Die Umschaltung erfolgt erst nach isolierten Datenbank- und Browsertests der vollständigen Funktionen.

### Dart-Portierung: Datenfunktionen und API · 13. Dezember 2026

- Die lokale Dart-Anwendung verwendet das bestehende PostgreSQL-Schema und signierte Better-Auth-Sitzungen. Anmeldung, Registrierung mit E-Mail-Code, Passwort-Reset, Dashboard, Lerngruppen, Schulen und Klassen, Raumpartner, Buchungen, Kalenderexport, Administration und öffentliche Partnerprofile wurden in Dart ergänzt. Logos werden nach Größen- und Pixelprüfung als WebP gespeichert. Ein separater Dart-Worker verarbeitet Buchungsmails mit Lease und Wiederholversuch.
- Die isolierte PostgreSQL-Datenbank enthält ausschließlich synthetische Konten und Buchungen. Geprüft wurden bestehende Sitzungen, Passwortprüfung und -wechsel, Registrierung und Reset über ein lokales SMTP-Postfach, Rollen- und Mandantengrenzen, Buchung und Storno, idempotente API-Buchung, Admin-Anträge, Partnerprofil und Logo, Buchungsmail sowie Tutorregistrierung mit null Punkten und Rückerstattung bei Modellfehler.
- `dart analyze` meldete keine Probleme. Der Dart-Docker-Build kompilierte Webserver und Worker; die lokale Vorschau antwortete auf `/` und `/health` mit HTTP 200. Der Next.js-Bestand bestand Typecheck, ESLint, vier Vitest-Tests und Produktionsbuild. `pnpm audit --prod --audit-level high` meldete drei bekannte `cross-spawn`-Befunde im bestehenden Node-Abhängigkeitsbaum (ein kritischer, zwei hohe). Die öffentliche Domain antwortete weiter mit HTTP 200 und läuft weiterhin auf Next.js.
- Die Dart-Umstellung ist noch nicht produktiv freigegeben. Der Website-KI-Pfad wurde nur mit leerem Guthaben und fehlgeschlagenem Modellaufruf geprüft; ein erfolgreicher HTTPS-Modellaufruf sowie vollständige Browser-, Sicherheits- und Lastprüfungen stehen aus. Die Docker-Vorschau hat absichtlich keine produktiven Zugangsdaten. Das GitHub-Repository bleibt unverändert.

### Dart-Umschaltung der aktiven Website · 13. Dezember 2026

- Der Dart-Webserver läuft als Docker-Container `benconnect-dart-web` auf `127.0.0.1:31900`; nginx leitet `benconnect.cyou` dorthin. Ein zweiter Docker-Container `benconnect-dart-booking-mail` verarbeitet die Buchungsmails. Der bisherige Next.js-Webdienst bleibt auf `127.0.0.1:3001` als Rückfalloption gestartet; sein Mailworker wurde gestoppt und für den Systemstart deaktiviert. Die vorherige nginx-Konfiguration wurde unter `/etc/nginx/sites-available/benconnect-preview.before-dart-20261213` gesichert. Das GitHub-Repository wurde nicht verändert.
- Der Docker-Build kompilierte Webserver und Worker. Der Testcontainer mit der vorhandenen PostgreSQL-Instanz meldete `/api/health` bereit und lieferte die Partnerseite mit HTTP 200. Die öffentliche Domain lieferte nach der Umschaltung Startseite, Partnerseite, Login und Registrierung mit HTTP 200; geschützte Seiten leiteten ohne Sitzung zum Login weiter. Browserprüfungen bei 390 und 1280 Pixeln bestätigten Startseite, Funktionen, Partner, Login und Registrierung ohne horizontalen Überlauf oder JavaScript-Fehler. `/api/health` blieb über nginx öffentlich gesperrt.
- Die isolierte Testdatenbank bestätigte zusätzlich API-Buchung und Wiederholung mit gleicher Kennung, Stornierung, Tutorregistrierung, Sperre bei leerem Guthaben und Rückerstattung nach simuliertem Modellfehler. Ein erfolgreicher externer Website-KI-Aufruf war mangels konfiguriertem Modell nicht prüfbar; der Endpunkt liefert in dieser Konfiguration `model_unavailable`.

### Repository-Übernahme und Abhängigkeitsprüfung · 13. Dezember 2026

- Der Quellstand der aktiven Dart-Website und der bisherige Next.js-Rückfallstand wurden für den Hauptbranch vorbereitet. Die getrennte, ältere Python-/Flutter-Anwendung im GitHub-Repository wird durch diesen Stand ersetzt; ihre Git-Historie bleibt erhalten.
- `cross-spawn` wurde über pnpm auf 7.1.2 und `effect` auf 3.22.6 angehoben. Der Produktions-Abhängigkeitsaudit meldete danach keine bekannten Schwachstellen. Typecheck, ESLint, vier Vitest-Tests, Next.js-Produktionsbuild und Dart-Analyse bestanden auf dem vorbereiteten Stand.

### CI-Runner nach Repository-Push · 13. Dezember 2026

- Der erste GitHub-CI-Lauf bestand Installation, Typecheck, Lint, Datenbankmigration, Datenbanktests und Build. Der Browser-Schritt scheiterte ausschließlich daran, dass `ubuntu-latest` auf Ubuntu 26.04 lief, das Playwright 1.58.2 nicht unterstützt. Der Workflow ist deshalb auf das von Playwright unterstützte Ubuntu 24.04 festgelegt.

### Anmeldung und Abmeldung · 14. Dezember 2026

- Der Login führt nach erfolgreicher Anmeldung zur ursprünglich angeforderten geschützten Seite zurück. Fehlerhafte Zugangsdaten erhalten den Rückweg; externe Weiterleitungsziele werden abgewiesen. Die Login-Seite zeigt eine Bestätigung nach dem Abmelden.
- `GET /logout` zeigt für angemeldete Nutzer eine Bestätigungsseite und verändert die Sitzung nicht. `POST /logout` beendet die Sitzung, löscht beide Session-Cookie-Varianten und leitet zur Login-Seite weiter. Ungültig kodierte Session-Cookies verursachen keinen Serverfehler mehr.
- Isolierte Browser- und HTTP-Tests mit synthetischem Konto bestätigten die Anmeldung mit einem vom bisherigen Node-Code erzeugten Argon2id-Hash, fehlgeschlagene Anmeldung, Rückleitung einschließlich Suchparametern, Abweisung externer Ziele, die Abmeldeseite, Sitzungswiderruf und HTTPS-Cookie-Attribute. `dart analyze` meldete keine Probleme; der Docker-Build kompilierte Webserver und Worker.
- Nach der Live-Aktualisierung antworteten `/health` und die Login-Seite mit HTTP 200. Ohne Sitzung leitet `/logout` zur Login-Seite mit Abmeldebestätigung weiter; geschützte Unterseiten leiten mit erhaltenem Rückweg zum Login. Der neue Webcontainer läuft mit dem gebauten Image.

### Native API für iOS und macOS · 15. Dezember 2026

- Die API stellt widerrufbare Bearer-Sitzungen für native Apps bereit. In der Datenbank liegt nur ein SHA-256-Digest des App-Tokens; Web-Sitzungen und ihre Origin-Prüfung bleiben getrennt. Ergänzt wurden JSON-Routen für Registrierung, Passwort-Reset, Profil und Sitzungen, Dashboard, Lerngruppen, Räume, Buchungen, Kalender, Schulen und Klassen, Raumpartner, Partnerprofile, Verwaltung einschließlich Logo-Upload sowie öffentliche Inhalte. Die Routen und Feldnamen sind in `docs/native-api.md` und `docs/native-openapi.yaml` dokumentiert.
- Isolierte Tests mit synthetischen Konten bestätigten Token-Anmeldung und Widerruf, Admin-Sperre, Schul- und Raumpartnergrenzen, Profiländerung, E-Mail-Code-Registrierung, Passwort-Reset mit Widerruf alter Sitzungen, Partnerprofil und normalisierten Logo-Upload. Der bisherige Browser-Login blieb funktionsfähig. `dart analyze` und die OpenAPI-YAML-Prüfung bestanden.
- Der Docker-Build des Dart-Webservers bestand. Nach dem Austausch des Live-Webcontainers meldete `/health` HTTP 200; öffentliche Inhalte unter `/api/v1/content` meldeten HTTP 200 und die Admin-Liste ohne Anmeldung HTTP 401. Der Live-Webcontainer verwendet das neu gebaute Image.

### Englische Rechtstexte · 15. Dezember 2026

- Impressum, Datenschutzerklärung und Nutzungsbedingungen sind im Dart-Webdienst auf Englisch verfügbar. Die englischen Seiten verlinken auf die deutschen Originale mit den veröffentlichten Kontakt- und Betriebsangaben.
- Dart-Analyse, Docker-Produktionsbuild, Typecheck, ESLint und zehn Vitest-Tests mit isolierter Datenbank bestanden. Der Browsertest bestätigte auf dem isolierten Container und auf der öffentlichen Domain die englischen Inhalte aller drei Seiten, die gespeicherte Sprachwahl und den Rückwechsel zu Deutsch.
- Der interne Healthcheck meldete nach der Veröffentlichung Erfolg. Der pnpm-Abhängigkeitsaudit meldete einen Befund mit niedrigem Schweregrad.

### Anmeldung und Mitgliedschaft in Lerngruppen

- Angemeldete Nutzer können sich über die Kopfzeile abmelden. Beim Beitritt oder Austritt in öffentlichen Lerngruppen bleibt die Suche erhalten. Volle Gruppen zeigen ihren Status direkt auf der Karte.
- Der isolierte Browsertest mit drei Testkonten bestätigte Anmeldung mit Rückkehr zur Gruppensuche, Beitritt, serverseitiges Teilnehmerlimit, Austritt, Abmeldung und Widerruf der Sitzung. Die Origin-Prüfung wies einen fremden Ursprung ab.
- Dart-Analyse, Docker-Produktionsbuild, Typecheck, ESLint und zehn Vitest-Tests bestanden. Der pnpm-Audit meldete einen Befund mit niedrigem Schweregrad. Auf der öffentlichen Domain wurden die Anmeldeseite und die Weiterleitung beim anonymen Zugriff auf Lerngruppen geprüft.

### Vollständige englische Fassungen der Rechtstexte

- Die englischen Rechtstexte folgen den deutschen Vorlagen abschnittsweise. Die bereits veröffentlichten Betreiber- und Kontaktangaben werden aus den deutschen Quelldokumenten übernommen. Die Datenschutzfassung enthält die Angaben zum Hosting und zur KI-Verarbeitung.
- Dart-Analyse, Typecheck, ESLint und zehn Vitest-Tests mit isolierter Datenbank bestanden. Der pnpm-Abhängigkeitsaudit meldete einen Befund mit niedrigem Schweregrad.
- Der Docker-Produktionsbuild und der interne Healthcheck bestanden. Der Browsertest bestätigte lokal und auf der öffentlichen Domain die Abschnittsstruktur, Listeneinträge, Betreiber- und Kontaktangaben sowie die gespeicherte Sprachwahl.

### Leere Seite nach Formularaktionen

- Live reproduziert: Der doppelt gesetzte Referrer-Policy-Header endete auf `no-referrer`. Chromium sendete beim Formular-POST `Origin: null`, worauf der serverseitige Origin-Schutz HTTP 403 zurückgab.
- nginx liefert jetzt einen einzigen Header mit `same-origin`. Nach dem Konfigurationstest und Reload wurde der Login-POST auf der Domain mit einer synthetischen Adresse geprüft: Er liefert HTTP 303 und bei ungültigen Daten die sichtbare Fehlermeldung. Ein fremder Origin erhält weiter HTTP 403.
- An- und Abmeldung, Beitritt, Austritt, Teilnehmerlimit und Widerruf der Sitzung bestanden im Browser gegen den veröffentlichten Dart-Container hinter einem isolierten nginx mit Testdaten. Typecheck, ESLint und zehn Vitest-Tests bestanden. Der pnpm-Audit meldete einen Befund mit niedrigem Schweregrad. Die Korrektur betrifft die nginx-Konfiguration und benötigt keinen neuen Anwendungsbuild.

### Lerngruppenchat

- Öffentliche und schulinterne Lerngruppen haben einen Chat für aktuelle Mitglieder. Für schulinterne Gruppen prüft der Server zusätzlich die Schulmitgliedschaft. `GET` und `POST /api/v1/groups/{id}/messages` lesen und speichern Nachrichten.
- Die Prisma-Migration wurde in der isolierten Testdatenbank und produktiv angewendet. Typecheck, ESLint, Dart-Analyse, Docker-Produktionsbuild und zehn Vitest-Tests bestanden. Beide OpenAPI-Dokumente wurden erfolgreich eingelesen.
- Der isolierte Browser- und API-Test bestätigte Versand in beide Richtungen, Seitenwechsel, Ausgabe von Nachrichten als Klartext, Eingabeprüfung, Abweisung fremder Origins und Sperre nach Verlust der Gruppen- oder Schulmitgliedschaft. Die veröffentlichte API antwortete ohne Sitzung mit HTTP 401. Der pnpm-Audit meldete einen Befund mit niedrigem Schweregrad.

### Einladungen in Lerngruppen

- Eigentümerinnen und Eigentümer allgemeiner Lerngruppen können verifizierte Konten über den Anzeigenamen suchen und einladen. Die Einladung muss im Dashboard oder in der App angenommen werden; niemand wird ohne Zustimmung Mitglied. Zusätzlich gibt es einmalige Einladungslinks ohne Ablauf, die nur als SHA-256-Digest gespeichert werden und bis zum Beitritt oder Widerruf gelten. Schulgebundene Gruppen bleiben bei der Schulmitgliedschaft.
- Die Migration `202612170001_group_invitations` wurde auf der isolierten Testdatenbank `bc_invite_test` angewendet; alle 19 Migrationen liefen durch. Prisma-Schema, Migration und Prisma-Diff stimmen überein. `prisma validate` und `prisma generate` bestanden.
- Der isolierte HTTP-Test der Weboberfläche bestand 56 von 56 Prüfungen: Zugriff nur für Eigentümer, Namenssuche mit Escape von Platzhaltern, Einladung, Doppeleinladung, volle Gruppe, Annahme und Ablehnung im Dashboard, Link-Erstellung und einmalige Anzeige, Einlösen, verbrauchte und widerrufene Links, Widerruf sowie die Origin-Prüfung.
- Der isolierte API-Test bestand 31 von 31 Prüfungen: Einladungsliste, Suche, Einladung mit 201, 409 bei Doppeleinladung und voller Gruppe, Annahme und Ablehnung, Link-Erstellung mit 201, Einlösen mit 204 und 404, Widerruf und 401 ohne Anmeldung.
- Dart-Analyse ohne Befund und elf Dart-Tests bestanden. Typecheck und Vitest mit vier Tests bestanden; ESLint bestand ohne `apps/app/build/`, dessen Flutter-Webausgabe die Konfiguration bisher nicht ausschließt.
- Die Flutter-Änderungen (Einladungsbereich, Dialog zum Einladen, Beitritt per Link) sind formatiert. Die Domänen-Tests liefen als reines Dart-Paket (6 Tests). Ein Kompilieren oder Testen mit dem Flutter-SDK fand hier nicht statt.
- Der Next.js-Build der Weboberfläche (`pnpm --filter @benconnect/web build`) bestand, nachdem die Abhängigkeiten in der Arbeitskopie vollständig installiert waren.
- Noch nicht geprüft: die Anonymisierung mit den neuen Löschregeln für Einladungen und Links über die Weboberfläche, die Annahme einer Einladung bei gleichzeitig voller Gruppe, der Widerruf von Links in der Flutter-App und ein Lauf gegen die Produktion.

### Tutorenvereinbarung

- Der bereitgestellte Text vom 15. Dezember 2026 ist vollständig unter `/Tutor`, `/tutor` und `/tutorenvereinbarung` verfügbar. Die Fußzeile verlinkt auf die Vereinbarung.
- Dart-Analyse, Docker-Produktionsbuild, Typecheck, ESLint und zehn Vitest-Tests mit isolierter Datenbank bestanden. Der Browsertest bestätigte im isolierten Container und auf der öffentlichen Domain alle drei Pfade, den vollständigen Wortlaut aller 20 Abschnitte und den Link in der Fußzeile.
- Der interne Healthcheck bestand. Der pnpm-Abhängigkeitsaudit meldete einen Befund mit niedrigem Schweregrad.

### Tutorbewerbungen und Elternzustimmung

- Angemeldete Konten können sich unter `/Tutor` bewerben. Der Server verlangt die Zustimmung zu Nutzungsbedingungen und zur datierten Tutorenvereinbarung. Das Geburtsdatum dient der Prüfung der Altersgrenze und wird nicht gespeichert.
- Minderjährige warten auf die Elternentscheidung. Der E-Mail-Link ist sieben Tage gültig und speichert eine Entscheidung erst nach Absenden des Formulars. Nach erfolgreicher Elternzustimmung beziehungsweise bei volljährigen Antragstellern kann die Verwaltung unter `/admin/tutors` freischalten. Die Freischaltung legt das Tutor-Guthaben mit null Punkten an.
- Die Prisma-Migration lief isoliert und produktiv. Produktiv wurden auch die beiden ausstehenden Migrationen für das Tutor-Guthaben angewendet. Dart-Analyse, Docker-Produktionsbuild, Typecheck, ESLint und zehn Vitest-Tests bestanden. Der pnpm-Audit meldete einen Befund mit niedrigem Schweregrad.
- Der isolierte Browser- und SMTP-Test bestätigte Pflichtzustimmung, Volljährigen-Antrag, den E-Mail-Text, Zustimmung und Ablehnung, Einmalverwendung, Schutz vor eigenem und fremdem Origin-Zugriff sowie vor vorzeitiger Freischaltung, Admin-Freigabe und das Tutor-Guthaben. Die Live-Prüfung bestätigte Bewerbungsseite, Vereinbarung, Behandlung eines ungültigen Elternlinks und den Anmeldeschutz der Verwaltung.

### Gemeinsamer Host: Beeps und BenConnect

- `beeps.finders.page` hat eigene aktive Nginx-Serverblöcke, ein eigenes gültiges TLS-Zertifikat und den Docker-Upstream `127.0.0.1:31876`. BenConnect verwendet `benconnect.cyou` und `127.0.0.1:31900`.
- `scripts/check-shared-host-isolation.sh` prüft die getrennten Hostnamen und Upstreams, `nginx -t` sowie die lokale HTTPS-Erreichbarkeit vor und nach BenConnect-Deployments. Der Lauf am 16. Dezember 2026 bestand; Beeps antwortete öffentlich und lokal mit HTTP 200.
- Die Klassenhomepage-Implementierung und ihre Bereitstellung sind damit noch nicht bestätigt. Bei der späteren Nginx-Erweiterung dürfen ausschließlich Hostnamen unter `*.klassen.benconnect.cyou` zugeordnet werden.

### BenConnect Klassen · 16. Dezember 2026

- Begonnen: gemeinsame Klassenhomepages im aktiven Dart-System mit Klassen, Mitgliedern, Spitznamenhistorie, Nachrichten, Hausaufgaben, Textabgaben und privaten Rückmeldungen. Die bestehenden Schulrollen dienen als Lehrkraftfreigabe. Die Datenbankmigration ist additiv.
- Einmalcode-SSO mit separater Host-Cookie-Sitzung, serverseitige Rollenprüfung, Veröffentlichungssichtbarkeit und Hostnamenvalidierung sind implementiert. Die Nginx-Wildcard-Vorlage verweist nur auf den BenConnect-Upstream `127.0.0.1:31900`.
- Die Migration bestand in einer isolierten PostgreSQL-Datenbank. Ein isolierter Lauf bestätigte Erstellen einer Klasse, dynamische Host-Zuordnung, Abweisung eines fremden Hosts, Ausschluss privater Hausaufgaben für anonyme Nutzer, Einmalverwendung des SSO-Codes und eine Textabgabe. Prisma-Schemavalidierung und ein Dart-Produktionsbuild bestanden in Containern.
- Offen: visueller Editor, vollständige Module, Dateiuploads, Kalender, Stundenplan, Benachrichtigungen, Einladungs- und Berechtigungsverwaltung, Schuljahreswechsel, vollständige Tests und produktive Bereitstellung. Die Projektanforderungen sind noch nicht vollständig erfüllt.
- Nachprüfung: Der finale Dart-Produktionsbuild und `dart analyze` bestanden. Der neue Sicherheitstest für Spitznamen, Hostnamen und Rücksprungpfade bestand. Prisma-Schema, sämtliche Migrationen in einer frischen isolierten Datenbank, Typecheck, ESLint und zehn Vitest-Tests bestanden. `pnpm audit --prod` meldete keine bekannten Schwachstellen.
- Die Wildcard-Nginx-Vorlage bestand einen separaten Konfigurationstest. `certbot renew --cert-name klassen.benconnect.cyou --dry-run --non-interactive --no-random-sleep-on-renew` simulierte die Erneuerung erfolgreich. Der bestehende Deploy-Hook testete Nginx und lud es neu; die Beeps-/BenConnect-Isolationsprüfung bestand davor und danach. Der neue Klassen-Serverblock wurde dabei nicht aktiviert.

### BenConnect Klassen: Teilbereitstellung

- Am 16. Dezember 2026 wurde vor der produktiven Migration ein PostgreSQL-Backup geprüft. `prisma migrate deploy` wendete `202612160001_classrooms` erfolgreich an. Der neue Dart-Container bestand zunächst auf einem separaten lokalen Port den Healthcheck und die Host-/Routenprüfungen, bevor er den aktiven Webcontainer auf `127.0.0.1:31900` ersetzte.
- Der Nginx-Wildcard-Serverblock wurde nach `nginx -t` aktiviert. Öffentlich bestätigte TLS-Prüfung, HTTP 404 für unbekannte Klassenhosts (auch `/login` und `/style.css`), HTTP 303 für das geschützte Klassendashboard ohne Sitzung, HTTP 401 für die geschützte API sowie HTTP 200 für BenConnect und Beeps. Die Isolationsprüfung bestand vor und nach dem Reload.
- Es gibt noch keine produktive Klasse. Erstellung, SSO mit einem echten Konto, private Inhalte und Abgabe wurden isoliert, aber nicht mit Produktivdaten geprüft. Die Basisdomain `klassen.benconnect.cyou` hat aktuell keinen öffentlichen DNS-Eintrag; bestehende Wildcard-Klassendomains lösen auf. Die Cloudflare-DNS-Konfiguration blieb unverändert.
- Die Teilbereitstellung ist keine Erfüllung des vollständigen Projektauftrags. Editor, Uploads, weitere Inhaltsmodule, umfassende Einladungen und Berechtigungen sowie weitere geforderte Tests bleiben offen.

### Lehrkräfte-Bewerbung und Startseiten-Einstiege · 16. Dezember 2026

- `/lehrer` bietet eine Bewerbung für bestehende Schulen. BenConnect-Admins prüfen Anträge unter `/admin/teachers`. Nur die manuelle Freigabe vergibt die bestehende `SchoolMember`-Rolle `TEACHER`; eine vorhandene `ADMIN`-Rolle bleibt erhalten. Die Startseite enthält funktionierende Links zu „Lehrer werden“ und „Tutor werden“.
- Die Migration `202612160002_teacher_application` wurde zuerst in einer isolierten PostgreSQL-Datenbank und nach geprüftem Backup produktiv angewendet. Der isolierte Ablauf bestätigte Antrag, doppelte Bewerbung, fehlende Admin-Berechtigung, Freigabe, Rollenvergabe und anschließende Berechtigung zur Klassenerstellung.
- Prisma-Schema, Dart-Analyse, Dart-Produktionsbuild, Typecheck, ESLint und zehn Vitest-Tests bestanden. `pnpm audit --prod` meldete keine bekannten Schwachstellen. Die Live-Prüfung bestätigte `/lehrer` (200), `/Tutor` (200), beide Startseiten-Links, geschützte Admin- und Klassenrouten sowie Beeps (200). Produktiv wurde kein Testantrag erzeugt.

### Kurze Klassennamen, Schülerdateien und Pinnwand · 16. Dezember 2026

- Zweistellige Spitznamen wie `9d` und `8a` sind nach der Formatmigration zulässig. Die öffentliche Klassenadresse `9d.klassen.benconnect.cyou` antwortete nach der Bereitstellung mit HTTP 200.
- Schüler können pro Hausaufgabe bis zu drei Dateien (PDF, PNG, JPG oder TXT; maximal 10 MB je Datei) abgeben. Downloadzugriff erhält nur der Schüler selbst oder eine berechtigte Lehrkraft derselben Klasse. Dateien liegen in der gesicherten Datenbank; die Downloadantwort erzwingt einen Anhang.
- Lehrkräfte gestalten die Homepage als Pinnwand: Module ausblenden, Karten per Ziehen oder Tasten anordnen und eigene Textkarten hinzufügen. Die Speicherung prüft die Lehrkraftrolle serverseitig. Schüler können die Pinnwand nicht bearbeiten.
- Die Migrationen `202612160004_classroom_submission_files` und `202612160005_classroom_board` bestanden zuerst in der isolierten Testdatenbank und wurden nach einem geprüften Backup produktiv angewendet. Isoliert bestätigt: Upload und Download, Abweisung anderer Schüler und Klassen, Lehrkraftzugriff, Dateigrenze, Typprüfung sowie Pinnwandbearbeitung und deren Rollensperre. Dart-Analyse, Dart-Sicherheitstest, Docker-Build, Prisma-Validierung, Typecheck, ESLint, zehn Vitest-Tests und `pnpm audit --prod` bestanden.
- Live bestätigt: BenConnect, `/lehrer`, `/Tutor`, der Pinnwand-Code, `9d.klassen.benconnect.cyou`, interner Healthcheck und Beeps antworten mit HTTP 200. Unangemeldeter Dateizugriff liefert HTTP 404. Die gemeinsame Host-Isolationsprüfung bestand vor und nach dem Nginx-Reload. Produktiv wurden keine Testabgaben erzeugt.
- Weitere im ursprünglichen Klassenauftrag genannte Module wie Kalender, Stundenplan und Benachrichtigungen sind noch nicht umgesetzt.

### Rebuild-Etappe 1 · 16. Dezember 2026

- Die bisherige Arbeitskopie wurde auf dem Branch `rebuild/benconnect-2.0` als Commit `333583f` gesichert (39 Dateien). Vor dem Commit fand ein Muster-Scan keine Zugangsdaten.
- Bestätigt: `dart analyze` in `apps/dart` ohne Befunde, `tsc --noEmit` und `eslint .` jeweils mit Exit-Code 0.
- Vitest lief mit `--configLoader runner` (eine Testdatei, vier Tests, alle bestanden). Ohne diesen Schalter bricht die Konfiguration unter Node 18.19.1 mit `ERR_REQUIRE_ESM` ab. Die Integrationstests benötigen eine Datenbank und liefen hier nicht.
- Nicht bestätigt: Dart-Tests (`test`-Paket fehlt in `apps/dart/pubspec.yaml`), Flutter-Builds (kein Flutter-Projekt im Repository).
- Die Bestandsaufnahme und der Etappenplan stehen in `docs/BENCONNECT-2.0-BESTANDSAUFNAHME.md`.

### Rebuild-Etappen 2 bis 6 · 16. Dezember 2026

- Datenexport unter `/dashboard/settings/export` (JSON, ohne Passwort-Hashes und Sitzungs-Token). Die Abfragen wurden gegen die Produktionsdatenbank mit leeren Ergebnismengen geprüft; ein vollständiger Export mit echten Daten ist nicht geprüft.
- Dart: `dart test` (Sicherheitsregeln der Klassen-Slugs) und `dart analyze` bestanden.
- Flutter-App `apps/app`: `flutter analyze` ohne Befunde, `flutter test` mit 8 bestandenen Tests, `flutter build web --release` erfolgreich. Android, iOS, macOS, Windows und Linux sind nicht gebaut.
- Stand und offene Punkte: `docs/BENCONNECT-2.0-BESTANDSAUFNAHME.md`, Abschnitt 5.
- Nicht umgesetzt: Kontolöschung, Eltern-Rolle, Untis, Zoom, Tutorenpunkte, Umfragen, Support-Tickets, Zwei-Faktor-Anmeldung. Diese brauchen fachliche oder rechtliche Entscheidungen.

### Kontoanonymisierung · 17. Dezember 2026

- Unter Einstellungen lässt sich das Konto nach Passwortbestätigung anonymisieren (`/dashboard/settings/anonymize`). Name und E-Mail werden ersetzt, Anmeldung, Sitzungen und Gruppen-, Klassenhomepage- und Schulmitgliedschaften werden entfernt. Von der Person verfasste Inhalte bleiben als „Gelöschtes Konto“ erhalten.
- Blockiert, solange die Person Klassenleitung ist oder die letzte Verwaltung einer Schule oder des Systems ist.
- Geprüft: Die SQL-Anweisungen laufen in einer isolierten Testdatenbank (Schema-Kopie, Testdaten) mit dem erwarteten Ergebnis. Nicht geprüft: der vollständige Ablauf im Browser und auf der Produktion.

### Klassenhomepage: Vorlagen und Link-/API-Karten · 17. Dezember 2026

- Die Homepage-Verwaltung bietet drei Vorlagen: Pinnwand, Raster und Liste. Neue Kartentypen sind Linkkarte und API-Schnittstelle (Methode, Adresse, Beschreibung) zusätzlich zu Textkarten.
- Adressen müssen https sein und dürfen keine Zugangsdaten enthalten. Die Prüfung läuft auf dem Server (`normalizeClassroomLayout`); der Editor prüft zusätzlich.
- Das gespeicherte Format ist `{template, cards}`. Ältere Listen werden beim Lesen weiter angezeigt; das Speichern schreibt das neue Format. Es ist keine Datenbankmigration nötig.
- Das Formularlimit für den Board-Endpunkt wurde auf 256 KB angehoben, weil 20 Karten mit Text die bisherigen 16 KB überschreiten.
- Geprüft: `dart test` mit 8 Tests (Prüfregeln, Seitenausgabe mit escaped Inhalten), `dart analyze` ohne Befunde, JavaScript-Syntax per `node --check`. Nicht geprüft: Bedienung im Browser und der Ablauf gegen die Datenbank.

### Deploy-Stand · 17. Dezember 2026

- Commit `42149e0` (Klassenhomepage: Vorlagen sowie Link- und API-Karten) läuft auf der Produktion als `benconnect-rebuild-2:latest`. Health und Hauptpfade wurden von außen geprüft.
- Rollback-Container: `benconnect-dart-web-pre-rebuild2-20261217`.
- Push des Branches `rebuild/benconnect-2.0` nach GitHub ist erfolgt. Der Remote-Stand ist `3637b7a` (mit `5bdf760` und der Handy-Änderung aus „Dashboard auf dem Handy“). Der Abschnitt wurde am 18. Dezember korrigiert: Eine frühere Fassung dieses Satzes sagte, der Branch existiere auf dem Remote noch nicht.
- Offen: Browser-Test der Kontoanonymisierung und der Klassenhomepage mit echten Konten.

### Dashboard auf dem Handy · 18. Dezember 2026

- Die Seitenleiste der Dashboard-Übersicht bleibt auf schmalen Bildschirmen (bis 720 px) nicht mehr fixiert. Sie scrollt mit dem Inhalt, und die Navigation ordnet sich in zwei Spalten an. Auf Desktop bleibt die Seitenleiste fixiert.
- Chromium-Test mit dem gerenderten Dashboard-Markup und der geänderten Stylesheet, ohne laufenden Server und ohne Anmeldung: bei 500 px Breite war die Seitenleiste vorher 571 px hoch und lag nach dem Scrollen dauerhaft über dem Inhalt. Danach ist sie 362 px hoch und verschwindet beim Scrollen. Bei 1280 px bleibt sie fixiert.
- Typecheck, ESLint und Vitest für die Weboberfläche sind nicht betroffen, weil nur `apps/dart/web/style.css` geändert wurde. `dart analyze` meldete keine Probleme, `dart test` bestand 11 von 11 Tests.
- Offen: Die obere Kopfzeile bleibt auf allen Seiten fixiert und nimmt auf dem Handy etwa 236 px ein. Eine Entscheidung dazu steht aus.

### Verwaltungsseite gegliedert · 18. Dezember 2026

- Die Verwaltung unter `/admin` hat eine Sprungleiste mit Anzahl je Abschnitt, Karten mit Zählern und Zeilen für Konten, Gruppen, Schulen, Raumpartner, Räume und Buchungen. Ablehnen, Löschen, Stornieren und Entziehen sind rot hervorgehoben.
- Formularfelder, Aktionen und Texte sind unverändert; geprüft wurde, dass alle Feldnamen und Aktionen der Seite identisch sind.
- Geprüft mit synthetischen Testdaten: `dart analyze` ohne Befunde, `dart test` 11 von 11. Im Chromium-Test mit 500 px und 1280 px Breite gab es keinen horizontalen Überlauf.
- Offen: Die Seite ist lokal gerendert, nicht gegen die laufende Anwendung mit Anmeldung getestet. Die Änderung ist noch nicht auf dem Server.

### BenConnect-Logo · 18. Dezember 2026

- Das eingereichte Logo (`apps/dart/web/brand/logo.webp`, 2000 × 667 px) ersetzt in der Kopfzeile das Buchsymbol und den Schriftzug. Es wird über `/brand/logo.webp` mit einem Tag Cache ausgeliefert.
- Auf weißem Hintergrund bleibt die dunkle Schrift auch im Dunkelmodus lesbar.
- Geprüft: `dart analyze` ohne Befunde, `dart test` 11 von 11, Rendering mit Testdaten bei 500 px mit sichtbarem Logo.
- Offen: Die Seite ist lokal gerendert, nicht auf dem Server. Das Logo fehlt noch als Favicon und in Mails.

### Live-Stand Gruppeneinladungen, Verwaltung und Logo · 18. Dezember 2026

- Der Stand `39c0014` läuft als Image `benconnect-rebuild-3:latest` im Container `benconnect-dart-web` (Port 31900) und im Mailworker `benconnect-dart-booking-mail`.
- Vor der Änderung wurde ein Datenbank-Dump unter `/root/backups/benconnect-before-group-invitations-20261218.dump` erstellt; `pg_restore -l` zeigte die Tabellen. Die Migration `202612170001_group_invitations` wurde mit `prisma migrate deploy` angewendet; `migrate status` meldet danach keine offenen Migrationen.
- Rollback: die früheren Container `benconnect-dart-web-pre-invite-20261218` und `benconnect-dart-booking-mail-pre-invite-20261218` sind gestoppt erhalten. Für einen Rückfall den neuen Container stoppen, den alten umbenennen und starten. Die zusätzlichen Tabellen können bestehen bleiben.
- Geprüft: `scripts/check-shared-host-isolation.sh` vor und nach der Änderung bestanden; Health `/health` HTTP 200; über die Domain `/`, `/style.css`, `/brand/logo.webp` (image/webp), `/api/v1/content` und `/robots.txt` HTTP 200; geschützte Seiten ohne Anmeldung HTTP 303 bzw. 401; unbekannte Seite HTTP 404.
- Nicht geprüft auf dem Server: Einladungen, Admin-Seite und Logo mit echten Konten. Dafür wurden keine Konten angelegt, weil die Anwendung mit echten Daten läuft.

### Räume auf der Live-Datenbank gelöscht · 18. Dezember 2026

- Auf Anweisung wurden alle fünf Räume der Live-Datenbank gelöscht, zusammen mit neun Buchungen (davon drei bestätigt) und ihren Zeitfenstern und Mailvorgängen. Die Löschung lief in einer Transaktion, die Zählwerte danach waren 0, 0 und 0.
- Vorher wurde ein Dump unter `/root/backups/benconnect-before-delete-rooms-20261218.dump` erstellt; `pg_restore -l` zeigte die Tabellen.
- Die Anwendung antwortet danach weiter. Die Raumpartner und Konten blieben unverändert.

### Verwaltungs-Schaltflächen live · 18. Dezember 2026

- Der Stand `29e0ba9` läuft als Image `benconnect-rebuild-4:latest` im Container `benconnect-dart-web` (Port 31900) und im Mailworker `benconnect-dart-booking-mail`. Es gab keine Schemaänderung und keine Migration.
- Rollback: die vorherigen Container `benconnect-dart-web-pre-buttons-20261218` und `benconnect-dart-booking-mail-pre-buttons-20261218` sind gestoppt erhalten.
- Geprüft: `/health` 200 lokal; über die Domain `/`, `/style.css`, `/brand/logo.webp` (image/webp), `/api/v1/content` und `/robots.txt` 200; `/admin` und `/dashboard` 303; unbekannte Seite 404. `scripts/check-shared-host-isolation.sh` bestanden.
- Nicht geprüft: die Schaltflächen der Verwaltungsseite im angemeldeten Zustand. Die Änderung ist mit `dart analyze` und `dart test` geprüft.

### Raumpartner löschen in der Verwaltung · 18. Dezember 2026

- Die Verwaltung kann einen Raumpartner löschen. Das Löschen steht in einem zugeklappten Bereich und braucht ein Bestätigungsfeld.
- Der Server verweigert das Löschen, wenn der Raumpartner Buchungen hat, auch stornierte. Dann bleibt alles unverändert und die Verwaltung zeigt einen Hinweis. Ohne Buchungen werden Räume, Zeitfenster und Zugänge mit entfernt.
- Geprüft: sieben Tests gegen eine frische, isolierte PostgreSQL-17-Datenbank auf Loopback mit allen Migrationen. Ohne Bestätigung, für Nicht-Admins, bei unbekannter oder ungültiger ID, bei Raumpartner ohne Räume, mit Räumen ohne Buchungen, mit bestätigter und mit stornierter Buchung. `dart analyze` ohne Befunde; die Unit-Tests bestanden.
- Auf dem Server ausgerollt als Image `benconnect-rebuild-5:latest` (Commit `37f4d5c`). Keine Schemaänderung. Rollback-Container: `benconnect-dart-web-pre-delete-20261218` und `benconnect-dart-booking-mail-pre-delete-20261218`.
- Geprüft auf dem Server: `/health` 200; öffentliche Seiten wie zuvor; `/admin` 303; Shared-Host-Prüfung bestanden.
- Nicht geprüft: das Löschen auf der Live-Datenbank. Dafür gibt es dort keine Testdaten, und ein Versuch würde echte Daten verändern.

### Schalter für helles und dunkles Design · 18. Dezember 2026

- Oben rechts in der Kopfzeile gibt es den Schalter "Dunkel" bzw. "Hell". Die Wahl wird im Browser gespeichert und vor dem ersten Anzeigen angewendet. Ohne Wahl folgt die Seite weiterhin der Systemeinstellung.
- Geprüft im Headless-Chrome: Klick wechselt Design und Beschriftung, die Auswahl bleibt nach dem Neuladen erhalten, Hell und Dunkel werden korrekt dargestellt. `dart analyze` ohne Befunde, die Tests bestanden.
- Auf dem Server ausgerollt als Image `benconnect-rebuild-6:latest` (Commit `e7ceeaa`) im Web-Container und im Mailworker. Keine Schemaänderung. Rollback-Container: `benconnect-dart-web-pre-theme-20261218` und `benconnect-dart-booking-mail-pre-theme-20261218`.
- Nicht umgestellt: die eigenständigen Seiten des Klassenbereichs (`lib/classrooms.dart`) haben eigene HTML-Kopfzeilen und zeigen den Schalter nicht.
### Sicherheitshinweis minimatch · 18. Dezember 2026

- GitHub meldete für den Standard-Branch eine niedrige Schwachstelle in `minimatch` 11.0.6 bis 11.0.9 (GHSA-3924-r96c-gp9w), die über `@typescript-eslint/typescript-estree` nur in der Entwicklungsumgebung verwendet wird.
- Behoben durch eine gezielte pnpm-Überschreibung `minimatch@^11.0.1` auf 11.0.10 in `package.json`. Die Lockdatei ändert nur die drei betroffenen Einträge.
- Geprüft: `pnpm install --frozen-lockfile` bestanden, `pnpm audit` meldet 0 Befunde, Typecheck, Lint, Vitest (4 von 4) und der Produktionsbuild bestanden.
