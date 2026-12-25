# Deployment

Diese Konfiguration dient dem Aufbau einer isolierten Staging-Instanz. Vor einem produktiven Betrieb gelten die offenen Freigabepunkte der Roadmap.

1. Node-Abhängigkeiten auflösen, Lockdatei prüfen und versionieren. Die Containerkonfiguration erwartet diese Datei.
2. `.env` mit restriktiven Dateirechten anlegen. Für das Compose-Datenbankpasswort ein URL-sicheres Geheimnis verwenden. SMTP-Verbindung und Absender festlegen. Für das Produktionsimage muss `APP_ORIGIN` auf eine HTTPS-Origin zeigen.
3. `docker compose config --quiet` und `docker compose up -d --build` auf der isolierten Instanz ausführen. Migrationen laufen vor Web und Worker.
4. TLS-Zertifikat für `benconnect.cyou` und `www.benconnect.cyou` einrichten und die nginx-Vorlage nach `nginx -t` aktivieren. Port 3000 nur auf Loopback belassen. Für Cloudflare Full (strict) verwenden. Für die Client-IP hinter Cloudflare die gepflegten IPv4- und IPv6-Netze von Cloudflare mit `set_real_ip_from` und `real_ip_header CF-Connecting-IP` im nginx-Server konfigurieren. Den Anwendungskopf `X-BenConnect-Client-IP` aus nginx setzen.
5. Gesundheitsprüfung, SMTP, Buchung, Stornierung und Backup-Restore mit synthetischen Testdaten prüfen.

Im Pilotbetrieb richtet ein autorisierter Betreiber verifizierte Anbieter und Mitgliedschaften manuell ein. Den Anbieter und seine ausschließliche Kostenfreiheit vor der Zuordnung prüfen. Das Partnerportal erlaubt danach, geeignete Räume und Zeitfenster einzutragen. Räume mit Alters-, Aufsichts- oder Genehmigungsanforderungen warten auf automatische Berechtigungsprüfung.

Das optionale Profil `monitoring` startet Prometheus und Grafana. Setze vor dem Start `GRAFANA_ADMIN_PASSWORD`. Grafana ist nur auf Loopback erreichbar. Prometheus erfasst aktuell die Datenbankprüfung und deren Laufzeit. S3 und weitere Komponentensignale stehen aus.

## Freigabe

- Die Vorschau verwendet eigene Testdaten und bleibt mit `ENABLE_REGISTRATION=false` und `X-Robots-Tag: noindex, nofollow` von der Freigabe getrennt.
- Eine eigene Produktionsdatenbank bereitstellen. Produktionsgeheimnisse, SMTP-Zugang und den privaten Backup-Schlüssel außerhalb des Repositories verwahren. Testkonten und Vorschau-Passwörter bleiben in der Vorschau.
- Für Selbstregistrierung mit E-Mail-Code `ENABLE_REGISTRATION=true` und `ENABLE_EMAIL_OTP=true` im Webdienst setzen, sobald der produktive Mailversand geprüft und die Freigabe erteilt ist. Der Code bestätigt die E-Mail-Adresse beim Erstellen des Kontos. Für spätere Anmeldungen verwenden alle Konten ihr Passwort.
- Bei Cloudflare Email Sending `SMTP_HOST=smtp.mx.cloudflare.net`, `SMTP_PORT=465` und `SMTP_USER=api_token` setzen. `SMTP_PASSWORD` aus einem serverseitigen Secret mit der Berechtigung „Email Sending: Edit“ laden. Der Vorschau-Dienst liest den Token als `SMTP_PASSWORD` aus `/etc/benconnect/smtp.env` (Dateirechte `0600`). `MAIL_FROM` muss zu einer für den Versand eingerichteten Domain gehören. Für öffentliche Empfänger die Beschränkungen des Cloudflare-Tarifs und die Zustellung an kontrollierte Testpostfächer prüfen.
- Den Worker mit demselben SMTP-Dienst starten und eine Testbuchung samt Bestätigung, Zugriff mit einem zweiten Raumpartnerkonto und Stornierung prüfen.
- Verschlüsselte Sicherungen an ein unabhängiges, privates Ziel schreiben und einen Wiederherstellungslauf auf einer separaten Datenbank prüfen. Alarmierung für fehlgeschlagene Sicherungen, Web-Readiness und Worker-Rückstand einrichten.
- Impressum, Datenschutz, Nutzungsbedingungen, Kontakt für Datenschutz und Sicherheitsmeldungen sowie den Umgang mit Minderjährigen und Moderation gemäß den offenen Projektprüfungen freigeben. Vor öffentlicher Registrierung muss das abgestimmte Einwilligungsverfahren auch in der Anwendung greifen.
- Erst nach Abschluss der für den gewählten Startumfang geltenden Freigabepunkte die öffentliche Registrierung aktivieren. Bei einem Vorfall die Registrierung schließen und bei Bedarf den vorherigen geprüften Versionsstand bereitstellen. Rücksicherung nur nach Prüfung des möglichen Datenverlusts.

## Aktive Dart-Instanz · 13. Dezember 2026

Die aktive Domain wird über nginx an den Docker-Container `benconnect-dart-web` auf `127.0.0.1:31900` weitergeleitet. `benconnect-dart-booking-mail` ist der Docker-Mailworker. Beide verwenden die bestehende PostgreSQL-Datenbank und die vorhandenen, außerhalb des Repositories gespeicherten Geheimnisse. Der vorherige Next.js-Dienst läuft auf `127.0.0.1:3001` als Rückfalloption; sein Systemd-Mailworker ist deaktiviert. Details und Rückfallweg stehen in `apps/dart/README.md`. `apps/dart/compose.production.yaml` ist eine Vorlage für spätere Containerstarts; die aktiven Container wurden direkt mit Docker gestartet.
