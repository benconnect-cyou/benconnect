import Link from "next/link";
import { ArrowRight, CalendarDays, MapPin, UsersRound } from "lucide-react";

import { getLanguage } from "../lib/language";

export default async function Home() {
  const en = await getLanguage() === "en";
  return <div>
    <section className="stack hero">
      <div className="stack">
        <h1>{en ? "Learn together. Achieve more." : "Gemeinsam lernen. Mehr erreichen."}</h1>
        <p className="muted">{en ? "Find a study group for your subject and book a free room for your next meeting." : "Finde eine Lerngruppe für dein Fach und reserviere einen kostenlosen Raum für euer nächstes Treffen."}</p>
        <div className="cluster">
          <Link href="/register" className="button">{en ? "Create an account" : "Konto erstellen"} <ArrowRight size={17} aria-hidden="true" /></Link>
          <Link href="/features" className="button secondary">{en ? "Explore features" : "Funktionen ansehen"}</Link>
        </div>
      </div>
      <div className="card preview stack" aria-label={en ? "Product preview" : "Produktvorschau"}>
        <h2>{en ? "Your study plan" : "Dein Lernplan"}</h2>
        <details open><summary><UsersRound className="inline mr-2" size={19} aria-hidden="true" /> {en ? "Find a study group" : "Lerngruppe finden"}</summary><p>{en ? "Search by subject and join a group with places available." : "Suche nach einem Unterrichtsfach und tritt einer Gruppe mit freien Plätzen bei."}</p></details>
        <details><summary><MapPin className="inline mr-2" size={19} aria-hidden="true" /> {en ? "Book a study room" : "Lernraum reservieren"}</summary><p>{en ? "Choose a room and an available time for your meeting." : "Wähle einen Raum und einen freigegebenen Zeitraum für euer Treffen."}</p></details>
        <details><summary><CalendarDays className="inline mr-2" size={19} aria-hidden="true" /> {en ? "View your booking in the calendar" : "Termin im Kalender sehen"}</summary><p>{en ? "Confirmed bookings appear in your calendar automatically." : "Bestätigte Reservierungen erscheinen automatisch in deinem Kalender."}</p></details>
      </div>
    </section>
    <section className="stack">
      <h2>{en ? "Studying with BenConnect" : "So lernst du mit BenConnect"}</h2>
      <div className="grid">
        <article className="card stack"><h3>{en ? "Study groups" : "Lerngruppen"}</h3><p>{en ? "Find a group for your subject or start your own." : "Finde eine Gruppe für dein Fach oder erstelle eine eigene."}</p></article>
        <article className="card stack"><h3>{en ? "Booking calendar" : "Buchungskalender"}</h3><p>{en ? "See confirmed bookings in your dashboard and export them to your calendar app." : "Sieh bestätigte Lernraumtermine im Dashboard und exportiere sie für deine Kalender-App."}</p></article>
        <article className="card stack"><h3>{en ? "Free study rooms" : "Kostenlose Lernräume"}</h3><p>{en ? "Book an available room and keep track of the booking in your calendar." : "Reserviere einen freigegebenen Raum und behalte deine Buchung im Kalender im Blick."}</p></article>
      </div>
    </section>
    <section className="grid">
      <article className="card stack"><h2>{en ? "For students" : "Für Schülerinnen und Schüler"}</h2><p>{en ? "Organize your study group and check available rooms in one place." : "Organisiere deine Lerngruppe und prüfe verfügbare Räume an einem Ort."}</p></article>
      <article className="card stack"><h2>{en ? "For schools" : "Für Schulen"}</h2><p>{en ? "School administrators manage members and private study groups in their school workspace." : "Schuladmins verwalten Mitglieder und interne Lerngruppen im eigenen Schulbereich."}</p><Link href="/schools">{en ? "Information for schools" : "Informationen für Schulen"}</Link></article>
      <article className="card stack"><h2>{en ? "For room providers" : "Für Raumpartner"}</h2><p>{en ? "Verified organizations can offer free study rooms and check bookings." : "Verifizierte Einrichtungen können kostenlos nutzbare Räume bereitstellen und Buchungen prüfen."}</p><Link href="/providers">{en ? "Information for room providers" : "Informationen für Raumpartner"}</Link></article>
    </section>
    <section className="stack">
      <h2>{en ? "Frequently asked questions" : "Häufige Fragen"}</h2>
      <details className="card"><summary>{en ? "How much does a booking cost?" : "Was kostet eine Reservierung?"}</summary><p>{en ? "Booking and using any listed study room is free." : "Die Reservierung und Nutzung aller angebotenen Lernräume ist kostenlos."}</p></details>
      <details className="card"><summary>{en ? "Where can I find my booking reference?" : "Wo finde ich meine Buchungsnummer?"}</summary><p>{en ? "Once confirmed, your booking reference appears in the dashboard and in your confirmation email." : "Nach der Bestätigung steht die Buchungsnummer im Dashboard und in deiner Bestätigungs-E-Mail."}</p></details>
    </section>
  </div>;
}
