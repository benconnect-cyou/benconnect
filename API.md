# API

Die [OpenAPI-Datei](docs/openapi.yaml) beschreibt die Web-Endpunkte. Für iOS und macOS gibt es zusätzlich die [native API](docs/native-api.md) und ihre [OpenAPI-Spezifikation](docs/native-openapi.yaml) mit einem Bearer-Token. Webanfragen mit Sitzungscookie behalten die Origin-Prüfung; native Anfragen senden `Authorization: Bearer <token>`.

Fehler enthalten `{"error":{"code":"…"}}`. Die Wiederholung einer Reservierungsanfrage verwendet denselben `requestKey` und dieselben Eingabedaten. Fehlgeschlagene externe Buchungen, OAuth-Clients, API-Schlüssel und Webhook-Verträge gehören zur späteren Partner-API.

## Website-Entwürfe für Tutorinnen und Tutoren

| Methode und Pfad | Eingabe | Ergebnis |
| --- | --- | --- |
| `POST /api/v1/website-ai/tutors` | Kein Request-Body | Die Verwaltung schaltet Tutor-Konten nach einer Bewerbung unter `/Tutor` frei. Neue Tutor-Konten starten mit 0 Punkten. Eine Wiederholung liefert das aktuelle Guthaben als `{"points":…}`. |
| `GET /api/v1/website-ai/balance` | BenConnect-Sitzung des Tutor-Kontos | Eigenes Guthaben und Preis pro Entwurf, zum Beispiel `{"points":0,"generationCost":1}`. |
| `POST /api/v1/website-ai/generations` | `{"requestKey":"550e8400-e29b-41d4-a716-446655440000","prompt":"Erstelle eine Lernseite über Brüche."}` | `201` mit `{"html":"…"}`. BenConnect berechnet einen Punkt pro erfolgreichem Entwurf. |
| `POST /api/v1/website-ai/page` | `{"slug":"mathe-lehrer","requestKey":"550e8400-e29b-41d4-a716-446655440000"}` | `200` mit `{"slug":"mathe-lehrer","url":"https://mathe-lehrer.pages.finders.page"}`. Veröffentlicht den erfolgreichen Entwurf mit dieser Kennung unter einer öffentlichen Adresse. Ein Tutor hat genau eine Seite. Eine erneute Veröffentlichung ersetzt Inhalt und Name. |
| `GET /api/v1/website-ai/page` | BenConnect-Sitzung des Tutor-Kontos | Aktuelle Seite als `{"slug":…,"url":…,"publishedAt":…}` oder `404 page_not_found`. |
| `DELETE /api/v1/website-ai/page` | BenConnect-Sitzung des Tutor-Kontos | `200` mit `{"removed":true}`, die Seite ist danach nicht mehr erreichbar. |

Der Name (Slug) besteht aus 2 bis 63 Zeichen aus Kleinbuchstaben, Ziffern und Bindestrichen. Er darf weder mit einem Bindestrich beginnen noch enden. Reservierte Namen wie `www`, `admin` oder `api` antwortet der Server mit `422 reserved_slug`. Ist der Name bei einem anderen Tutor vergeben, lautet die Antwort `409 slug_taken`.

Öffentliche Seiten laufen unter `https://<name>.pages.finders.page`. Sie antworten ohne Anmeldung mit dem gespeicherten HTML und setzen eine strenge Content-Security-Policy ohne Skripte. Die Adresse funktioniert erst, wenn der Wildcard-DNS-Eintrag, das Zertifikat und der Nginx-Block für `*.pages.finders.page` eingerichtet sind.

Bei einer Wiederholung mit gleichem Schlüssel und Prompt liefert BenConnect den fertigen Entwurf mit `200`. Solange der Aufruf läuft, antwortet der Server mit `409 generation_in_progress`. Bei einem Modellfehler gibt BenConnect den Punkt zurück und antwortet mit `502 generation_failed`. Für einen neuen Versuch nach einem Modellfehler verwendet der Client eine neue UUID. Nach einem Prozessabbruch gibt die nächste Generierungsanfrage desselben Kontos abgelaufene Reservierungen frei. Bei leerem Guthaben antwortet der Server mit `409 insufficient_points`.

### Modelldienst verbinden

Setze `WEBSITE_AI_URL` auf die HTTPS-Adresse des Modelldienstes und `WEBSITE_AI_API_KEY` auf dessen serverseitigen Schlüssel. Der Dienst muss `POST` mit `Authorization: Bearer …` und dem JSON-Feld `prompt` akzeptieren. Er liefert innerhalb von 25 Sekunden JSON mit einem nicht leeren String im Feld `html`. Prompts sind auf 4.000 Zeichen und HTML-Entwürfe auf 200.000 Zeichen begrenzt. Ohne gültige Modellkonfiguration liefert ein neuer Auftrag `503 model_unavailable`.

Der Modelldienst erhält den eingegebenen Prompt. Verwende dafür Inhalte ohne Personen- oder Betriebsdaten. BenConnect speichert fertige Entwürfe für Wiederholungsanfragen des jeweiligen Kontos. Behandle das generierte HTML im Client als unvertrauenswürdige Eingabe und zeige Vorschauen ausschließlich isoliert an.

## Native App: allgemeine Lerngruppen

Die Flutter-App verwendet zusätzlich `GET /api/v1/groups?q=`, `POST /api/v1/groups`,
`POST /api/v1/groups/{id}/join`, `POST /api/v1/groups/{id}/leave` und
`POST /api/v1/groups/{id}/delete` für eigene Gruppen.
Für Einladungen zu allgemeinen Lerngruppen siehe „Lerngruppen-Einladungen“ unten.
Diese Endpunkte setzen eine verifizierte Sitzung voraus. POST verlangt die konfigurierte
Origin. Schulgebundene Gruppen werden bewusst nicht über diese allgemeine Liste
freigegeben. Der Server prüft Kapazität und Eigentümerrolle transaktional.
Die vollständigen Eingaben und Statuscodes stehen in `docs/openapi.yaml`.

## Dart-Webserver: native Anmeldung

Wenn `/api/auth/*` (Better Auth auf Next.js) nicht verfügbar ist, verwendet
BenConnect Flutter auf dem Dart-Webserver `GET /api/v1/auth/session`,
`POST /api/v1/auth/sign-in` und `POST /api/v1/auth/sign-out`.
Der Dart-Webserver setzt dabei denselben signierten Sitzungscookie, den seine
Website verwendet. Anmeldung ist auf zehn Versuche pro Minute und Client
begrenzt; POST verlangt `APP_ORIGIN` als Origin. Nur verifizierte Konten erhalten
eine Sitzung. Diese Endpunkte gibt es nicht in der Next.js-Implementierung;
Clients erkennen sie am 404-Fallback. Eingaben und Statuscodes sind in
`docs/openapi.yaml` dokumentiert.

### Lerngruppenchat

- `GET /api/v1/groups/{id}/messages` liefert `messages` mit bis zu 50 Einträgen, neueste zuerst, und `nextBefore` für die nächste ältere Seite. Übergebe diesen Wert als `?before=…`. `nextBefore: null` bedeutet, dass es keine weitere Seite gibt.
- `POST /api/v1/groups/{id}/messages` erwartet JSON wie `{"text":"Hallo zusammen!"}` und antwortet mit HTTP 201 sowie der gespeicherten Nachricht. Nachrichten enthalten Klartext, eine ID, den UTC-Zeitstempel `createdAt` und `author` mit ID und Anzeigenamen.
- Beide Endpunkte verlangen eine aktuelle Gruppenmitgliedschaft, in Schulgruppen zusätzlich die Schulmitgliedschaft. Fehlende Berechtigung und unbekannte Gruppen führen zu HTTP 404. Apps nutzen `Authorization: Bearer <accessToken>`; Browser können die bestehende Sitzung verwenden. Schreibzugriffe mit Sitzungscookie erfordern die Origin der Website.

### Lerngruppen-Einladungen

Nur Eigentümerinnen und Eigentümer laden ein. Einladungen gelten für allgemeine Lerngruppen (ohne Schulbezug); schulgebundene Gruppen verwalten ihre Mitglieder weiterhin über die Schule.

- `GET /api/v1/group-invitations` liefert die offenen Einladungen des Kontos mit `groupName`, `subject` und `inviterName`.
- `POST /api/v1/group-invitations/{id}/accept` nimmt eine Einladung an (HTTP 204). Erst dann entsteht die Mitgliedschaft; die Kapazität wird in diesem Schritt geprüft. Bei voller Gruppe antwortet der Server mit 409 und die Einladung bleibt offen. `POST …/decline` lehnt ab (HTTP 204).
- `GET /api/v1/groups/{id}/invitations?q=…` sucht verifizierte Konten nach Anzeigename (mindestens 3 Zeichen, höchstens 80). E-Mail-Adressen werden nicht ausgegeben. Die Antwort enthält `id`, `name` und `invited`.
- `POST /api/v1/groups/{id}/invitations` mit `{"userId":"…"}` lädt ein Konto ein (HTTP 201). Bereits Mitglieder, bereits eingeladene Konten und volle Gruppen führen zu 409.
- `POST /api/v1/groups/{id}/invite-links` erstellt einen einmaligen Einladungslink ohne Ablauf (HTTP 201). `token`, `path` und `url` werden nur in dieser Antwort ausgegeben; der Server speichert nur einen Hash. `GET /api/v1/groups/{id}/invite-links` listet offene Links ohne Token.
- `POST /api/v1/group-invite-links/{id}/revoke` widerruft einen offenen Link (HTTP 204).
- `POST /api/v1/group-invite-links/redeem` mit `{"token":"…"}` tritt der Gruppe bei (HTTP 204). Der Link wird erst beim tatsächlichen Beitritt verbraucht. Ist er ungültig, widerrufen oder verbraucht, antwortet der Server mit 404; bei Mitgliedschaft oder voller Gruppe mit 409, und der Link bleibt offen.

Alle schreibenden Endpunkte verlangen dieselbe Anmeldung und Origin-Prüfung wie die übrigen Gruppenrouten. Die Einladung erfolgt ausschließlich über den Namen oder den Link; Konten werden nicht ohne Zustimmung Mitglied.
# Klassenhomepages (in Entwicklung)

Die folgenden Routen gehören zur aktiven Dart-Anwendung. Antworten mit privaten Daten benötigen eine gültige BenConnect-Sitzung oder ein gültiges Native-Bearer-Token; schreibende Cookie-Anfragen benötigen den passenden `Origin`-Header.

- `GET /api/classrooms/check-slug?slug=...`: Format, Verfügbarkeit, Vorschläge und URL.
- `GET /api/classrooms`: eigene Klassenhomepages.
- `POST /api/classrooms`: Klassenhomepage erstellen (Schulrolle `ADMIN` oder `TEACHER`).
- `GET /api/classrooms/{id}`: Details nur bei Klassenmitgliedschaft.
- `GET /api/public/classrooms/{slug}`: öffentliche Stammdaten einer aktiven Klasse.
- `GET /api/public/classrooms/{slug}/announcements`: nur veröffentlichte öffentliche Nachrichten.
- `GET /api/public/classrooms/{slug}/assignments`: nur veröffentlichte öffentliche Hausaufgaben.

Die Klassen-Subdomain bietet zusätzlich öffentliche HTML-Seiten unter `/`, `/nachrichten` und `/hausaufgaben`, geschützte Einzelaufgaben unter `/hausaufgaben/{id}`, Textabgaben per `POST /abgabe` sowie `/login`, `/auth/callback`, `/dashboard` und `POST /logout` für die separate Klassen-Sitzung. Weitere Endpunkte aus dem Projektauftrag sind noch nicht implementiert.
