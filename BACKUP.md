# Backup und Wiederherstellung

`scripts/backup.sh` erstellt einen PostgreSQL-Dump im Custom-Format und verschlüsselt ihn mit age. Ein prüfbarer Dateiname und die Erfolgsmeldung erscheinen nach Export und Verschlüsselung. Die Prüfsumme erkennt unbeabsichtigte Dateibeschädigung.

Archiv und Prüfsumme auf ein privates, unabhängiges Ziel übertragen und nach dem dokumentierten Aufbewahrungsplan löschen. Private age-Schlüssel separat verwahren. Die Umgebungs- und nginx-Konfiguration separat im verschlüsselten Konfigurationsarchiv sichern.

`scripts/restore.sh` benötigt das Sicherungsarchiv, die age-Identität und eine leere isolierte Datenbank. Die Wiederherstellung läuft in einer Transaktion. Danach Tabellen, ausgewählte eigene Buchungen und Kalender prüfen. SMTP während einer Wiederherstellungsübung trennen, damit wartende Versandaufträge keine tatsächlichen Empfänger erreichen.

Automatisierung, S3-Sicherung, externe Replikation und regelmäßige Wiederherstellungstests sind ausstehend.
