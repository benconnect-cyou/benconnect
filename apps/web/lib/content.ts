export const pages: Record<string, [string, string]> = {
  about: ["Über BenConnect", "BenConnect ist ein Bildungsprojekt. Es verbindet gemeinsame Lernplanung mit kostenlosen Lernorten."],
  features: ["Funktionen", "Erstelle und finde Lerngruppen, reserviere freigegebene Räume und verwalte Buchungen im persönlichen Kalender."],
  schools: ["BenConnect für Schulen", "Schulen können Mitglieder und schulinterne Lerngruppen in einem eigenen Bereich verwalten. Für kostenlose Lernräume können sich Einrichtungen als Raumpartner bewerben."],
  rooms: ["Kostenlose Lernräume", "Die Raumsuche im Dashboard zeigt freigegebene Räume verifizierter Einrichtungen. Dort findest du Zugangsbedingungen und freigegebene Zeitfenster."],
  providers: ["Für Raumpartner", "Verifizierte Einrichtungen können kostenlose Lernräume bereitstellen und Reservierungen anhand der Buchungsnummer prüfen."],
  partners: ["Partner und Förderer", "Hier findest du Organisationen, die BenConnect unterstützen. Die Partnerprofile geben einen Überblick über ihre Arbeit und verlinken auf ihre Websites."],
  contact: ["Kontakt", "Hier findest du den passenden Einstieg für Fragen zu Buchungen, Schulkonten und Raumpartneranträgen."],
  help: ["Hilfe", "Unter „Meine Buchungen“ findest du Buchungsnummer, Zugangshinweise und die Möglichkeit, künftige Reservierungen zu stornieren."],
  news: ["Neuigkeiten", "Schulen haben jetzt einen eigenen Bereich für Mitglieder und interne Lerngruppen. Einrichtungen können sich als Raumpartner bewerben."],
  changelog: ["Versionsänderungen", "Die wichtigsten Änderungen an BenConnect im Überblick."],
  privacy: ["Datenschutz im Überblick", "Dieser Überblick beschreibt, welche Daten BenConnect für Konten, Schulen, Raumbuchungen und Partneranträge verarbeitet."],
  imprint: ["Impressum", "Für diese Vorschau sind Betreiberangaben noch nicht veröffentlicht."],
  terms: ["Hinweise zur Nutzung", "Diese Hinweise erklären, wie du Lerngruppen, Lernräume und den Kalender nutzt."],
  security: ["Sicherheit", "BenConnect bestätigt die E-Mail-Adresse bei der Registrierung und prüft serverseitig, welche Daten ein Konto sehen oder ändern darf."],
  status: ["Systemstatus", "Aktuelle Datenbankprüfung"],
  login: ["Anmelden", "Melde dich mit deiner bestätigten E-Mail-Adresse an."],
  register: ["Konto erstellen", "Bestätige nach der Registrierung deine E-Mail-Adresse."],
  "forgot-password": ["Passwort zurücksetzen", "Fordere einen Link für ein neues Passwort an."],
  "reset-password": ["Neues Passwort festlegen", "Verwende mindestens zwölf Zeichen."],
};

type PageSection = { heading: string; text: string; link?: { href: string; label: string } };

export const pageSections: Partial<Record<string, PageSection[]>> = {
  about: [
    { heading: "Gemeinsam lernen", text: "Lerngruppen finden sich über das Unterrichtsfach zusammen. Verifizierte Einrichtungen stellen kostenlose Räume und buchbare Zeiten zur Verfügung.", link: { href: "/features", label: "Funktionen ansehen" } },
  ],
  features: [
    { heading: "Lerngruppen", text: "Suche nach einem Fach, tritt einer Gruppe mit freien Plätzen bei oder erstelle selbst eine Lerngruppe.", link: { href: "/dashboard/groups", label: "Lerngruppen öffnen" } },
    { heading: "Lernräume und Kalender", text: "Wähle in der Raumsuche ein freigegebenes Zeitfenster. Bestätigte Buchungen erscheinen im Kalender und können als ICS-Datei exportiert werden.", link: { href: "/dashboard/rooms", label: "Raumsuche öffnen" } },
    { heading: "Schulen", text: "Schuladmins verwalten ihre Mitglieder und legen Lerngruppen an, die innerhalb der Schule sichtbar sind.", link: { href: "/schools", label: "Mehr zur Schulverwaltung" } },
  ],
  schools: [
    { heading: "Einen Schulbereich einrichten", text: "Vertretungsberechtigte können mit einem bestätigten Konto einen Schulbereich beantragen. Die BenConnect-Administration prüft den Antrag. Nach der Genehmigung leitet das antragstellende Konto die Schulverwaltung." },
    { heading: "Mitglieder und Gruppen verwalten", text: "Schuladmins fügen bestätigte Konten per E-Mail-Adresse hinzu und verwalten die Lerngruppen ihrer Schule. Mitglieder öffnen den Schulbereich über ihr Dashboard." },
  ],
  providers: [
    { heading: "Antrag stellen", text: "Melde dich mit einem bestätigten Konto an, nenne deine Einrichtung und beschreibe die Räume. Den Stand der Prüfung siehst du im Antrag." },
    { heading: "Räume bereitstellen", text: "Nach der Genehmigung kannst du im Partnerportal Räume anlegen, Zeitfenster freigeben und Buchungsnummern für deine Einrichtung prüfen." },
  ],
  partners: [
    { heading: "Raumpartner werden", text: "Wenn du eine Einrichtung vertrittst und kostenlose Lernräume anbieten kannst, reiche einen Antrag ein.", link: { href: "/provider/apply", label: "Raumpartnerantrag öffnen" } },
    { heading: "Lernräume finden", text: "Die Raumsuche zeigt freigegebene Räume mit Standort, Kapazität und Zugangshinweisen.", link: { href: "/dashboard/rooms", label: "Zur Raumsuche" } },
  ],
  contact: [
    { heading: "Zugang und Buchungen", text: "In der Hilfe findest du die Schritte zur Anmeldung, Passwortänderung und Stornierung.", link: { href: "/help", label: "Hilfe öffnen" } },
    { heading: "Schulkonto", text: "Wenn dir ein Schulbereich fehlt, wende dich an die Schuladministration deiner Schule. Die Schulmitgliedschaften siehst du in deinem Dashboard.", link: { href: "/dashboard/schools", label: "Meine Schulen" } },
    { heading: "Raumpartner", text: "Den Antrag und seinen Bearbeitungsstand findest du im Bereich für Raumpartner.", link: { href: "/provider/apply", label: "Antrag und Status öffnen" } },
  ],
  help: [
    { heading: "Ich komme nicht in mein Konto", text: "Bei der Registrierung bestätigst du deine E-Mail-Adresse mit einem Code und legst ein Passwort fest. Danach meldest du dich mit E-Mail-Adresse und Passwort an.", link: { href: "/forgot-password", label: "Passwort zurücksetzen" } },
    { heading: "Ich möchte meinen Termin ändern", text: "Storniere die künftige Buchung unter „Meine Buchungen“. Suche anschließend einen anderen freigegebenen Termin.", link: { href: "/dashboard/bookings", label: "Meine Buchungen" } },
    { heading: "Ich finde meine Schule nicht", text: "Bitte deine Schuladministration, dein bestätigtes BenConnect-Konto der Schule zuzuordnen.", link: { href: "/dashboard/schools", label: "Meine Schulen" } },
  ],
  news: [
    { heading: "Schulinterne Lerngruppen", text: "Mitglieder sehen ihre Schulen und deren interne Gruppen unter „Meine Schulen“.", link: { href: "/dashboard/schools", label: "Zum Schulbereich" } },
    { heading: "Anträge für Raumpartner", text: "Einrichtungen können ihre Lernräume für die Prüfung vorschlagen und den Stand ihres Antrags verfolgen.", link: { href: "/provider/apply", label: "Zum Raumpartnerantrag" } },
  ],
  changelog: [
    { heading: "Schulverwaltung und Partneranträge", text: "Schulbereiche mit Mitgliedschaften und internen Gruppen sowie Antrag, Prüfung und Freigabe für Raumpartner." },
    { heading: "Raumbuchung und Zeitfenster", text: "Freigegebene Termine stehen am Raum im Partnerportal und in der Raumsuche. Bestätigte Buchungen erscheinen im Kalender und werden per E-Mail bestätigt." },
    { heading: "Registrierung und Anmeldung", text: "Ein E-Mail-Code bestätigt die Adresse beim Anlegen eines Kontos. Für spätere Anmeldungen verwendest du dein Passwort." },
  ],
  privacy: [
    { heading: "Konto und Sitzung", text: "Zum Konto gehören Anzeigename, E-Mail-Adresse und ein Passwort-Hash. Ein Sitzungscookie verbindet deinen Browser nach der Anmeldung mit deinem Konto." },
    { heading: "Schulen und Buchungen", text: "BenConnect speichert Schul- und Gruppenmitgliedschaften sowie Angaben zu deinen Buchungen wie Raum, Termin und Teilnehmerzahl. Berechtigte Raumpartner können Buchungsangaben für ihre Räume anhand der Buchungsnummer prüfen." },
    { heading: "E-Mails und Partneranträge", text: "BenConnect verschickt E-Mails für die Kontobestätigung, angeforderte Passwort-Resets und Buchungsbestätigungen. Die Administration kann Einrichtung, Beschreibung und Kontoadresse aus Raumpartneranträgen für die Prüfung einsehen." },
  ],
  terms: [
    { heading: "Kostenlose Lernräume", text: "Reservierung und Nutzung der angebotenen Lernräume sind kostenlos. Prüfe vor dem Besuch Standort, Zugangsbedingungen und Teilnehmerlimit." },
    { heading: "Buchungen verwalten", text: "Bestätigte Buchungen findest du im Dashboard. Wenn ihr einen Termin nicht wahrnehmen könnt, storniere die Buchung dort vor Beginn." },
    { heading: "Räume anbieten", text: "Stelle nur Räume für eine Einrichtung bereit, die du vertreten darfst, und gib nur Zeitfenster frei, in denen die Räume genutzt werden können." },
  ],
  security: [
    { heading: "Kontoschutz", text: "Passwörter werden mit Argon2id gehasht. Im Dashboard kannst du dein Passwort ändern und deine aktiven Sitzungen verwalten.", link: { href: "/dashboard/settings", label: "Kontoeinstellungen öffnen" } },
    { heading: "Berechtigungen", text: "Schulinterne Lerngruppen sind für Mitglieder der jeweiligen Schule sichtbar. Raumpartner prüfen Buchungen ihrer eigenen Einrichtung." },
  ],
};
