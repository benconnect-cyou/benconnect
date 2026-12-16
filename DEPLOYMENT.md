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

## Gemeinsamer Host mit Beeps

`beeps.finders.page` verwendet eigene aktive Nginx-Serverblöcke und den Docker-Upstream `127.0.0.1:31876`. BenConnect verwendet `benconnect.cyou` und `127.0.0.1:31900`. Neue Klassen-Subdomains dürfen ausschließlich auf `*.klassen.benconnect.cyou` passen; weder ein `default_server` noch ein allgemeines `*.page`- oder `*.finders.page`-Muster ist dafür geeignet. Die Beeps-Nginx-Dateien, der Beeps-Container und dessen Zertifikat bleiben bei BenConnect-Deployments unberührt.

Auf dem gemeinsamen Server vor und nach jeder Änderung an Nginx oder Docker `bash scripts/check-shared-host-isolation.sh` ausführen. Die Prüfung kontrolliert die Hostnamen, getrennten Upstreams, gültige Nginx-Konfiguration und lokale HTTPS-Erreichbarkeit beider Dienste. Bei einem Fehler keine neue Konfiguration aktivieren beziehungsweise auf die vorherige BenConnect-Konfiguration zurückgehen.

## Klassenhomepages: Voraussetzungen und Rollout

Das Zertifikat `/etc/letsencrypt/live/klassen.benconnect.cyou/fullchain.pem` deckt `klassen.benconnect.cyou` und `*.klassen.benconnect.cyou` ab. `certbot.timer` und der bestehende Deploy-Hook zum Testen und Neuladen von Nginx sind aktiv. Die Beeps-Konfiguration und deren Zertifikat sind davon getrennt.

Vor einer Freigabe den vollständigen Klassenumfang fertigstellen und in einer isolierten Datenbank testen. Dann die produktive Datenbank sichern und die neue SQL-Migration anwenden, den Dart-Webcontainer mit dem geprüften Image ersetzen, seinen Healthcheck prüfen und erst danach `infrastructure/nginx/classrooms.conf` als eigenen Serverblock aktivieren. Vor jedem Nginx-Reload `nginx -t` und `bash scripts/check-shared-host-isolation.sh` ausführen. Nach dem Reload BenConnect, Beeps, eine bekannte und eine unbekannte Klassen-Subdomain sowie Login, private Inhalte und Abgabe prüfen. Bei Problemen nur den neuen Klassen-Serverblock deaktivieren und den vorherigen BenConnect-Webcontainer wiederherstellen; die additive Migration kann zunächst bestehen bleiben.

### Teilbereitstellung vom 16. Dezember 2026

Der bisher implementierte Klassenumfang ist online. Die additive Migration `202612160001_classrooms` wurde nach einem geprüften Backup unter `/root/backups/benconnect-before-classrooms-20261216.dump` produktiv angewendet. Der aktive Container `benconnect-dart-web` nutzt das Image `benconnect-classrooms-final` auf `127.0.0.1:31900`; der vorherige Container `benconnect-dart-web-prev-20261216` ist gestoppt und dient als Rückfall. Der Klassen-Serverblock liegt unter `/etc/nginx/sites-enabled/benconnect-classrooms`. Die temporäre Deployment-Umgebungsdatei wurde entfernt.

Die Live-Prüfung bestätigte gültiges TLS und HTTP 404 für unbekannte Klassenhosts auf `/`, `/login` und `/style.css`, HTTP 303 für das geschützte Klassendashboard ohne Anmeldung, HTTP 401 für die geschützte Klassen-API sowie HTTP 200 für BenConnect und Beeps. Zurzeit gibt es produktiv noch keine Klassenhomepage; ein erfolgreicher produktiver Erstellungs- und Abgabeablauf konnte daher ohne Testdaten im Produktivsystem nicht geprüft werden. `klassen.benconnect.cyou` selbst löst derzeit öffentlich nicht per DNS auf; die Wildcard-Subdomains tun es. Die DNS-Konfiguration wurde nicht verändert.

Die Bereitstellung umfasst nur die im Abschnitt „Klassenhomepages“ der Dart-README beschriebenen Funktionen. Der vollständige Projektauftrag ist weiter offen. Ein Rückfall auf die vorherige Anwendung erfordert das Deaktivieren des Klassen-Nginx-Serverblocks, `nginx -t`, einen Nginx-Reload, das Stoppen des aktuellen Webcontainers und das Starten des gestoppten Rollback-Containers auf Port `31900`.

### Lehrkräfte-Bewerbung vom 16. Dezember 2026

Vor der neuen Migration `202612160002_teacher_application` wurde ein geprüfter Datenbank-Dump unter `/root/backups/benconnect-before-teacher-application-20261216.dump` erstellt. Die Migration wurde mit `prisma migrate deploy` produktiv angewendet. Das aktive Webimage heißt `benconnect-teachers-final`; der vorige Webcontainer `benconnect-dart-web-classrooms-prev-20261216` ist gestoppt und dient als Rückfall. Die temporäre Deployment-Umgebungsdatei wurde entfernt.

Live bestätigt: `/lehrer` und `/Tutor` antworten mit HTTP 200, die Startseite verlinkt beide Wege, `/admin/teachers` und `/dashboard/classrooms` leiten ohne Sitzung zur Anmeldung, unbekannte Klassenhosts liefern HTTP 404, Beeps antwortet mit HTTP 200. Die Rollenfreigabe selbst wurde mit isolierten Testkonten und einer isolierten Datenbank geprüft; produktiv wurde kein Testantrag angelegt.

### Pinnwand und Schülerdateien vom 16. Dezember 2026

Vor dem Rollout wurde `/root/backups/benconnect-before-classroom-board-20261216.dump` erstellt und mit `pg_restore -l` geprüft. Die additiven Migrationen `202612160004_classroom_submission_files` und `202612160005_classroom_board` sind produktiv angewendet. Das aktive Image heißt `benconnect-classroom-board:latest`; der frühere Container `benconnect-dart-web-pre-board-20261216` ist gestoppt. Nginx erlaubt auf Klassenhosts nun maximal 11 MB Anfragegröße. Für einen Anwendungsrückfall den aktuellen Webcontainer stoppen und den früheren Container als `benconnect-dart-web` starten; für den alten Uploadgrenzwert `/etc/nginx/sites-available/benconnect-classrooms.pre-board-20261216` wiederherstellen, `nginx -t` ausführen und Nginx neu laden. Die additiven Datenbankmigrationen können bestehen bleiben.

Die Live-Prüfung bestätigte BenConnect, `/lehrer`, `/Tutor`, `9d.klassen.benconnect.cyou`, den Pinnwand-Code, den internen Datenbank-Healthcheck und Beeps mit HTTP 200. Ein unangemeldeter Dateidownload wurde mit HTTP 404 abgewiesen. Produktive Schülerabgaben wurden nicht künstlich erzeugt; Upload und Rollenprüfung wurden mit isolierten Testdaten geprüft.
