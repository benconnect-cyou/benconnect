# Architektur

Next.js App Router bedient öffentliche Seiten, authentifizierte Oberflächen und die REST-Schnittstelle. `packages/core` enthält die Servermodule und Prisma. Ein separater Worker verwendet dieselbe Datenbank und arbeitet die transaktionale E-Mail-Warteschlange ab. Redis ist für verteilte Limits vorgesehen. Die Aufteilung folgt Betriebsgrenzen und benötigt keine Microservices.

PostgreSQL ist maßgeblich für Berechtigungen, Buchungen, Kalender und Versandaufträge. Gebuchte Zeiträume sind halboffen und werden als UTC-Zeitpunkte gespeichert. Eine PostgreSQL Exclusion Constraint verhindert überlappende bestätigte Reservierungen pro Raum. Die eindeutige Buchungsnummer ist ein Suchmerkmal im autorisierten Partnerportal. Benutzerbindung und Anbieterzugehörigkeit bleiben separate Zugriffskontrollen.

Externe Buchungssysteme benötigen später explizit konfigurierte Adapter und einen bestätigten Statusnachweis. Freie Anbieterregistrierung darf keine Räume veröffentlichen. Die interne Veröffentlichung ist an einen verifizierten Anbieter gebunden.

## Lizenzübersicht der vorgesehenen Hauptabhängigkeiten

Next.js, React, Tailwind CSS, Better Auth, Zod, Motion und Vitest verwenden MIT. Nodemailer verwendet MIT-0. Node.js verwendet überwiegend MIT. Lucide nutzt ISC. Prisma, TypeScript, Playwright und Prometheus verwenden Apache-2.0. PostgreSQL nutzt die PostgreSQL License. Redis 8 bietet AGPL-3.0 als Option, Grafana OSS verwendet AGPL-3.0. Die transitive Lizenzprüfung muss nach der Installation gegen die aufgelösten Pakete erfolgen.
