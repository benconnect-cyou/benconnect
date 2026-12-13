import { getLanguage } from "../../lib/language";
import Link from "next/link";
import type { Metadata } from "next";
import { z } from "zod";
import { database } from "@benconnect/core/db";
import { requireAccount } from "../../lib/session";
import { providerAccess } from "../../lib/provider-access";
import { berlinDate } from "../../lib/date";

import { addAvailability, createRoom, deactivateRoom, renameRoom } from "./actions";



export async function generateMetadata(): Promise<Metadata> {
  return { title: await getLanguage() === "en" ? "Room provider portal" : "Raumpartnerportal", robots: { index: false, follow: false } };
}
export const dynamic = "force-dynamic";

export default async function Provider({ searchParams }: { searchParams: Promise<{ number?: string; result?: string }> }) {
  const en = await getLanguage() === "en";
  const feedback: Record<string, string> = {
    invalid: (en ? "Check your details, confirmations and time slots." : "Prüfe deine Angaben, Freigaben und Zeitfenster."),
    denied: (en ? "You do not have permission to change this entry." : "Für diesen Eintrag fehlt die Berechtigung."),
    renamed: (en ? "Name saved." : "Name gespeichert."),
    created: (en ? "Room created. You can now add an available time slot." : "Raum erstellt. Gib jetzt ein Zeitfenster frei."),
    availability: (en ? "Time slot published." : "Zeitfenster freigegeben."),
    deactivated: (en ? "The room is no longer available for new bookings." : "Der Raum steht für neue Buchungen nicht mehr zur Verfügung."),
  };
  const user = await requireAccount();
  const db = database();
  const ownProvider = await providerAccess(db, user.id);
  const providers = await db.roomProvider.findMany({
    where: ownProvider,
    select: {
      id: true, name: true,
      rooms: {
        where: { active: true }, take: 50,
        select: {
          id: true, name: true,
          availability: {
            where: { end: { gt: new Date() } }, orderBy: [{ start: "asc" }, { id: "asc" }],
            select: { id: true, start: true, end: true },
          },
        },
      },
    },
  });
  if (!providers.length) return <div className="stack"><h1>{en ? "Room provider portal" : "Raumpartnerportal"}</h1><p>{en ? "Your account is not associated with a verified room provider." : "Dein Konto ist keinem verifizierten Raumpartner zugeordnet."}</p><Link href="/provider/apply">{en ? "Become a room provider" : "Raumpartner werden"}</Link></div>;

  const { number, result } = await searchParams;
  const parsed = z.uuid().safeParse(typeof number === "string" ? number.trim().toLowerCase() : null);
  const booking = parsed.success ? await db.roomBooking.findFirst({
    where: { number: parsed.data, room: { provider: ownProvider } },
    select: { number: true, roomName: true, start: true, end: true, attendees: true, status: true },
  }) : null;
  return <div className="stack narrow">
    <h1>{en ? "Room provider portal" : "Raumpartnerportal"}</h1>
    {typeof result === "string" && Object.hasOwn(feedback, result) && <p role="status">{feedback[result]}</p>}
    <form className="card stack"><label>{en ? "Booking reference" : "Buchungsnummer"}<input name="number" maxLength={36} required /></label><button>{en ? "Check booking" : "Buchung prüfen"}</button></form>
    {number !== undefined && !booking && <p role="status">{en ? "No booking with that reference was found for your organization." : "Für deinen Partnerzugang wurde keine Buchung mit dieser Nummer gefunden."}</p>}
    {booking && <article className="card stack">
      <h2>{booking.roomName}</h2>
      <p>{booking.status === "CONFIRMED" ? (en ? "Confirmed" : "Bestätigt") : booking.status === "CANCELLED" ? (en ? "Cancelled" : "Storniert") : (en ? "No active confirmation" : "Keine aktive Bestätigung")}</p>
      <p>{berlinDate(booking.start, en)} {en ? "to" : "bis"} {berlinDate(booking.end, en)} · {booking.attendees} {en ? "people" : "Personen"}</p>
      <p className="break">{en ? "Booking reference" : "Buchungsnummer"} {booking.number}</p>
    </article>}
    {providers.map((provider) => <section className="card stack" key={provider.id}>
      <h2>{provider.name}</h2>
      <details><summary>{en ? "List a free room" : "Kostenlosen Raum bereitstellen"}</summary>
        <form action={createRoom} className="stack">
          <input type="hidden" name="providerId" value={provider.id} />
          <label>{en ? "Room name" : "Raumname"}<input name="name" minLength={2} maxLength={100} required /></label>
          <label>{en ? "Public location with postcode" : "Öffentlicher Standort mit Postleitzahl"}<input name="location" minLength={3} maxLength={250} required /></label>
          <label>{en ? "Access instructions" : "Zugang vor Ort"}<textarea name="access" minLength={5} maxLength={1000} required /></label>
          <label>{en ? "Capacity" : "Kapazität"}<input name="capacity" type="number" min={1} max={100} required /></label>
          <label><span><input name="free" type="checkbox" required /> {en ? "Booking and use are completely free." : "Reservierung und Nutzung sind vollständig kostenlos."}</span></label>
          <label><span><input name="openAccess" type="checkbox" required /> {en ? "This room has no additional age, supervision or approval requirements." : "Für diesen Raum gelten keine zusätzlichen Alters-, Aufsichts- oder Genehmigungsanforderungen."}</span></label>
          <button>{en ? "Create room" : "Raum erstellen"}</button>
        </form>
      </details>
      {!provider.rooms.length && <p>{en ? "No active rooms." : "Keine aktiven Räume."}</p>}
      {provider.rooms.map((room) => <article className="stack" id={`room-${room.id}`} key={room.id}>
        <h3>{room.name}</h3>
        {room.availability.length ? <div>
          <p><strong>{en ? "Available time slots (Europe/Berlin)" : "Freigegebene Zeitfenster (Europe/Berlin)"}</strong></p>
          <ul>{room.availability.map((window) => <li key={window.id}>
            {berlinDate(window.start, en)} {en ? "to" : "bis"} {berlinDate(window.end, en)}
          </li>)}</ul>
          <Link href={`/dashboard/rooms?q=${encodeURIComponent(room.name)}`}>{en ? "View in room search" : "In der Raumsuche ansehen"}</Link>
        </div> : <p>{en ? "This room has no upcoming time slots." : "Für diesen Raum sind keine kommenden Zeitfenster freigegeben."}</p>}
        <details>
          <summary>{en ? "Manage room" : "Raum verwalten"}</summary>
          <form action={renameRoom} className="stack">
            <input type="hidden" name="id" value={room.id} />
            <label>{en ? "Room name" : "Raumname"} <input name="name" defaultValue={room.name} required minLength={2} maxLength={100} /></label>
            <button>{en ? "Save room name" : "Raumname speichern"}</button>
          </form>
        <form action={addAvailability} className="stack">
          <input type="hidden" name="roomId" value={room.id} />
          <label>{en ? "Start (Europe/Berlin)" : "Beginn (Europe/Berlin)"}<input type="datetime-local" name="start" required /></label>
          <label>{en ? "End (Europe/Berlin)" : "Ende (Europe/Berlin)"}<input type="datetime-local" name="end" required /></label>
          <p className="muted">{en ? "A time slot must last between 15 minutes and 24 hours." : "Ein Zeitfenster muss mindestens 15 Minuten und höchstens 24 Stunden dauern."}</p>
          <button>{en ? "Publish time slot" : "Zeitfenster freigeben"}</button>
        </form>
        <form action={deactivateRoom} className="stack mt-4">
          <input type="hidden" name="roomId" value={room.id} />
          <button className="secondary">{en ? "Disable new bookings for this room" : "Neue Buchungen für diesen Raum deaktivieren"}</button>
        </form>
        </details>
      </article>)}
    </section>)}
  </div>;
}
