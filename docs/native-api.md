# BenConnect API für iOS und macOS

Basisadresse: `https://benconnect.cyou/api/v1`. Antworten sind JSON, außer `204 No Content`. Fehler haben die Form `{"error":{"code":"…"}}`. Für alle geschützten Endpunkte sendet die App `Authorization: Bearer <accessToken>`. Der Token gilt sieben Tage, ist an eine widerrufbare Sitzung gebunden und gehört in die iOS/macOS Keychain. Er darf nicht in Logs oder URLs stehen. Alle Anfragen laufen über HTTPS.

## Anmeldung

`POST /native/auth/token` mit `{"email":"…","password":"…"}` liefert `accessToken`, `tokenType: "Bearer"`, `expiresIn: 604800` und `user`. Der Endpunkt setzt keinen Browser-Cookie. `GET /native/auth/me` prüft den Token; `POST /native/auth/revoke` beendet diese Sitzung mit `204`. Danach entfernt die App den Token aus der Keychain. Ungültige Zugangsdaten liefern `401`, zu viele Versuche `429`.

Die Registrierung und Passwortwiederherstellung sind ebenfalls per JSON verfügbar:

| Methode und Pfad | JSON-Eingabe | Ergebnis |
| --- | --- | --- |
| `POST /native/auth/register/start` | `name`, `email` | E-Mail-Code gesendet, sofern die Registrierung freigeschaltet ist |
| `POST /native/auth/register/verify` | `email`, `otp` (sechs Ziffern), `password` | Konto bestätigt |
| `POST /native/auth/password/forgot` | `email` | Link angefordert; die Antwort verrät nicht, ob ein Konto existiert |
| `POST /native/auth/password/reset` | `email`, `token`, `password` | Passwort geändert, alte Sitzungen widerrufen |

Diese Endpunkte geben `{"result":"…"}` zurück. Ohne E-Mail-Konfiguration liefern die Versandendpunkte `503`.

## Daten und Aktionen

Alle folgenden Endpunkte verwenden den Bearer-Token. Die bestehenden Web-Clients können weiterhin ihren Sitzungscookie samt Origin-Header verwenden. Schreibende Anfragen haben einen JSON-Body. Die gleichen Rollen- und Besitzprüfungen wie auf der Website gelten serverseitig.

| Bereich | Lesen mit `GET` | Schreiben mit `POST` |
| --- | --- | --- |
| Konto | `/me`, `/me/sessions`, `/dashboard` | `/me/name` (`name`), `/me/password` (`current`, `next`), `/me/sessions/revoke` (`id`) |
| Lerngruppen | `/groups?q=…` | `/groups` (Name, Beschreibung, Fach, Kapazität), `/groups/{id}/join`, `/groups/{id}/leave`, `/groups/edit`, `/groups/delete` |
| Gruppenchat | `/groups/{id}/messages?before=…` | `/groups/{id}/messages` mit JSON `{"text":"Hallo!"}` |
| Lerngruppen-Einladungen | `/group-invitations`, `/groups/{id}/invitations?q=…`, `/groups/{id}/invite-links` | `/group-invitations/{id}/accept`, `/group-invitations/{id}/decline`, `/groups/{id}/invitations` (`userId`), `/groups/{id}/invite-links`, `/group-invite-links/{id}/revoke`, `/group-invite-links/redeem` (`token`) |
| Räume | `/rooms?q=…`, `/rooms/{id}`, `/rooms/{id}/options` | — |
| Buchungen | `/bookings`, `/bookings/{id}`, `/calendar` | `/bookings`, `/bookings/{id}/cancel` |
| Schulen | `/schools`, `/schools/application`, `/schools/{id}`, `/schools/{id}/groups`, `/schools/{id}/members`, `/schools/{id}/classes` | `/schools/apply`, `/schools/manage`, `/schools/membership`, `/schools/classes/manage` |
| Raumpartner | `/providers`, `/providers/application`, `/providers/{id}`, `/providers/{id}/rooms`, `/providers/bookings/{number}` | `/providers/apply`, `/providers/rooms/create`, `/providers/rooms/rename`, `/providers/rooms/deactivate`, `/providers/rooms/availability` |
| Partnerprofile | `/partners` | — |
| Verwaltung | `/admin/users`, `/admin/groups`, `/admin/providers`, `/admin/rooms`, `/admin/schools`, `/admin/bookings`, `/admin/applications`, `/admin/partners` | `/admin/manage`, `/admin/review`, `/admin/partners/manage`, `/admin/partners/logo` |
| Website-KI | `/website-ai/balance` | `/website-ai/tutors`, `/website-ai/generations` |

`GET /content?lang=de` beziehungsweise `?lang=en` und `GET /partners` sind auch ohne Anmeldung verfügbar. Profilbilder veröffentlichter Partner sind unter `/api/partner-logos/{id}` erreichbar.

Die Aktions-Bodies verwenden die Feldnamen der entsprechenden Website-Formulare. Zahlen können als JSON-Zahl gesendet werden. Für die Bestätigungen `authorized`, `free` und `openAccess` wird `true` akzeptiert. Erfolgreiche Aktionen liefern `{"result":"saved"}` oder einen entsprechenden Ergebniscode; Validierungsfehler liefern `422`, fehlende oder fremde Ressourcen `404`, Konflikte `409`.

Für ein Partnerlogo sendet die Verwaltung an `/admin/partners/logo` `{"id":"<UUID>","mime":"image/png","data":"<Base64>"}`. JPEG und WebP werden ebenfalls akzeptiert. Der Server prüft Bildformat, Pixelzahl und Dateigröße und speichert ein normalisiertes WebP. Nur verifizierte Admin-Konten dürfen Verwaltungsdaten lesen oder ändern.

Die Buchungsanfrage verwendet `roomId`, eine neue UUID als `requestKey`, `start` und `end` als ISO-8601-Zeitpunkte mit Zeitzone sowie `attendees` als Zahl. Bei einer Wiederholung derselben Anfrage mit demselben `requestKey` wird die vorhandene Buchung geliefert. Die [Web-API-Spezifikation](openapi.yaml) beschreibt Buchungen und Website-KI genauer.

## Swift-Beispiel

```swift
struct LoginResponse: Decodable {
    let accessToken: String
    let tokenType: String
    let expiresIn: Int
}

var request = URLRequest(url: URL(string: "https://benconnect.cyou/api/v1/native/auth/token")!)
request.httpMethod = "POST"
request.setValue("application/json", forHTTPHeaderField: "Content-Type")
request.httpBody = try JSONSerialization.data(withJSONObject: [
    "email": email, "password": password
])
let (data, _) = try await URLSession.shared.data(for: request)
let login = try JSONDecoder().decode(LoginResponse.self, from: data)
// login.accessToken in der Keychain speichern.

var rooms = URLRequest(url: URL(string: "https://benconnect.cyou/api/v1/rooms")!)
rooms.setValue("Bearer \(login.accessToken)", forHTTPHeaderField: "Authorization")
let (roomsData, _) = try await URLSession.shared.data(for: rooms)
```

Die App muss HTTP-Statuscodes prüfen, bevor sie eine Erfolgsantwort dekodiert. Bei `401` entfernt sie den gespeicherten Token und zeigt die Anmeldung. Für die Kontoverwaltung verwendet sie `GET /me/sessions` und `POST /me/sessions/revoke`.
