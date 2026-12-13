# Sicherheit

Konten verwenden Better Auth mit Argon2id und verifizierter E-Mail. Autorisierung erfolgt serverseitig mit der aktuellen Sitzung und auf Datensatzebene. Registrierungen sind standardmäßig geschlossen. Vor einer öffentlichen Freigabe sind das altersabhängige Einwilligungsverfahren, die Moderationsprozesse und die in PRIVACY.md genannten Prüfungen erforderlich.

Räume und Buchungen haben keine Preisfelder. Datenbank-Constraints, transaktionale Buchung und Eigentümerfilter schützen die Reservierungsabläufe. Der Zugang zum Anbieterportal wird über die Zugehörigkeit zum verifizierten Anbieter bestimmt. Buchungsnummern allein berechtigen zu keinem Zugriff.

Sicherheitsmeldungen dürfen bis zur Einrichtung eines verifizierten Meldekanals keine Schülerdaten oder Geheimnisse enthalten. Vor Freigabe sind ein Meldekanal, Rotation, Incident-Prozesse sowie unabhängige ASVS-Prüfungen erforderlich.
