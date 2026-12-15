# BenConnect

Kostenlose Lerngruppen und Lernräume für Schülerinnen und Schüler. BenConnect ist ein Projekt von Benjamin Schröder aus Hamburg.

Die aktive Website läuft in Docker mit der Dart-Anwendung unter [apps/dart](apps/dart/README.md). Der Next.js-Quellstand in `apps/web` bleibt als Rückfalloption erhalten.

Der Entwicklungsstand enthält öffentliche Seiten, verifizierte Konten, Lerngruppen, die interne kostenlose Raumbuchung und ein Partnerportal. Der [Projektstand](ROADMAP.md) nennt Funktionen und Prüfungen. Registrierung wird über `ENABLE_REGISTRATION` und `ENABLE_EMAIL_OTP` gesteuert.

## Isolierte Entwicklung

Voraussetzungen sind Node.js 24 ab 24.11, pnpm 10.32.1, PostgreSQL 17 und ein SMTP-Dienst für E-Mail-Tests.

1. `.env.example` nach `.env` kopieren und lokale Werte setzen. `POSTGRES_PASSWORD` und `BETTER_AUTH_SECRET` getrennt mit `openssl rand -hex 32` erzeugen. Für lokale Prozesse auch `DATABASE_URL` setzen.
2. `./scripts/install.sh` ausführen. Das Skript löst beim ersten Start die noch fehlende Lockdatei auf.
3. `docker compose -f compose.yaml -f compose.dev.yaml up -d postgres redis` ausführen oder eine isolierte PostgreSQL-Instanz bereitstellen.
4. `set -a`, dann `source .env` und `set +a` im selben Terminal ausführen.
5. `pnpm db:migrate` und `pnpm dev` starten. Den E-Mail-Worker separat mit `pnpm --filter @benconnect/worker start` starten.

Details stehen in [Deployment](DEPLOYMENT.md), [API](API.md), [Architektur](ARCHITECTURE.md) und [Backup](BACKUP.md).

## Flutter-App

Der native App-Client liegt unter [`apps/flutter/`](apps/flutter/README.md).
Der Entwicklungsstand, die Installationsschritte und verbleibende Blocker sind
dort dokumentiert. Die App ist derzeit ein Entwicklungsstand und nicht für den
Produktivvertrieb freigegeben.
