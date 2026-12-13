# Threat Model

| Schutzgut und Grenze | Bedrohung | Maßnahme und ausstehender Nachweis |
|---|---|---|
| Browser → Web | Session-Missbrauch, CSRF, XSS | Bibliotheks-Cookies, SameSite, Origin-Prüfung der REST-Schreiboperationen, CSP am Proxy. Browser- und Sessionprüfung ausstehend. |
| Benutzer → Reservierung | IDOR, Wiederholung, Doppelbuchung | Eigentümerfilter, Idempotenzschlüssel pro Benutzer und Datenbank-Constraint. Integrationstest erforderlich. |
| Raumpartner → fremder Mandant | Zugriff auf Buchungen anderer Anbieter | Abfrageumfang aus der Anbietermitgliedschaft, reduzierte Feldauswahl. Negativtests erforderlich. |
| Schüler → andere Nutzer | Kontaktaufnahme, Standortoffenlegung | Authentifizierung, minimale Gruppendaten, geschlossene Registrierung. Kontaktfreigabe, Moderation und Altersverfahren ausstehend. |
| Worker → SMTP | Verlust und doppelte Zustellung | Datenbank-Outbox, Lease, Retry, deterministische Message-ID. SMTP bietet keine garantierte Deduplizierung. |
| Plattform → externer Anbieter | SSRF, Replay, gefälschte Bestätigung | Externe Adapter ausstehend. Voraussetzung sind feste Zielkonfiguration, gesicherter Egress und zeitgebundene Signaturen mit Replay-Speicher. |
| Betrieb → Backups | Datenabfluss, unbrauchbare Sicherung | Verschlüsselte Datenbankdumps und Wiederherstellung in separater Umgebung. Restore-Übung ausstehend. |
