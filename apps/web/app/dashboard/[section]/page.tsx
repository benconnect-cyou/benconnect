import { getLanguage } from "../../../lib/language";
import { notFound } from "next/navigation";
import { database } from "@benconnect/core/db";
import { bookingDetails } from "@benconnect/core/bookings";
import { listRooms } from "@benconnect/core/rooms";
import { requireAccount } from "../../../lib/session";
import { berlinDate } from "../../../lib/date";
import { BookingForm, CancelBooking } from "../../../components/booking-form";
import { GroupFields } from "../../../components/group-fields";
import { changeMembership, createGroup, deleteGroup, editGroup } from "../actions";




export default async function Section({ params, searchParams }: {
  params: Promise<{ section: string }>;
  searchParams: Promise<{ q?: string | string[]; result?: string | string[] }>;
}) {
  const en = await getLanguage() === "en";
  const statuses: Record<string, string> = {
    DRAFT: (en ? "Draft" : "Entwurf"), APPROVAL_REQUIRED: (en ? "Approval required" : "Genehmigung erforderlich"), REQUESTED: (en ? "Requested" : "Angefragt"),
    HELD: (en ? "Held" : "Vorläufig reserviert"), CONFIRMED: (en ? "Confirmed" : "Bestätigt"), REJECTED: (en ? "Rejected" : "Abgelehnt"), CANCELLED: (en ? "Cancelled" : "Storniert"),
    COMPLETED: (en ? "Completed" : "Abgeschlossen"), EXPIRED: (en ? "Expired" : "Abgelaufen"), FAILED: (en ? "Failed" : "Fehlgeschlagen"),
  };
  const messages: Record<string, string> = {
    invalid: (en ? "Check the study group details." : "Prüfe die Angaben zur Lerngruppe."), created: (en ? "Study group created." : "Lerngruppe erstellt."), deleted: (en ? "Study group deleted." : "Lerngruppe gelöscht."),
    join: (en ? "You joined the study group." : "Du bist der Lerngruppe beigetreten."), leave: (en ? "You left the study group." : "Du hast die Lerngruppe verlassen."),
    full: (en ? "This study group is full." : "Diese Lerngruppe ist voll."), missing: (en ? "This study group is unavailable." : "Die Lerngruppe ist nicht verfügbar."),
    edited: (en ? "Study group updated." : "Die Lerngruppe wurde aktualisiert."), capacity: (en ? "Capacity cannot be lower than the current membership." : "Das Limit muss die vorhandenen Mitglieder einschließen."),
    owner: (en ? "Group owners can delete their own group." : "Gruppeninhaber können ihre eigene Gruppe löschen."),
  };
  const { section } = await params;
  const user = await requireAccount();
  const db = database();
  const query = await searchParams;
  const q = typeof query.q === "string" ? query.q.trim().slice(0, 80) : "";

  if (section === "groups") {
    const groups = await db.learningGroup.findMany({
      where: { schoolId: null, ...(q ? { subject: { contains: q, mode: "insensitive" } } : {}) },
      include: { _count: { select: { members: true } }, members: { where: { userId: user.id }, select: { owner: true } } },
      orderBy: [{ createdAt: "desc" }, { id: "desc" }], take: 50,
    });
    const message = typeof query.result === "string" && Object.hasOwn(messages, query.result) ? messages[query.result] : null;
    return <div className="stack">
      <h1>{en ? "Study groups" : "Lerngruppen"}</h1>
      {message && <p role="status">{message}</p>}
      <form className="cluster"><label>{en ? "Search by subject" : "Nach Unterrichtsfach suchen"}<input name="q" defaultValue={q} maxLength={80} /></label><button>{en ? "Search" : "Suchen"}</button></form>
      <details className="card"><summary>{en ? "Create a study group" : "Lerngruppe erstellen"}</summary>
        <form action={createGroup} className="stack">
          <GroupFields en={en} />
          <button>{en ? "Create group" : "Gruppe erstellen"}</button>
        </form>
      </details>
      {groups.length === 0 && <p>{en ? "No study groups found." : "Es wurden keine Lerngruppen gefunden."}</p>}
      <div className="grid">
        {groups.map((group) => {
          const member = group.members[0];
          return <article key={group.id} className="card stack break">
            <h2>{group.name}</h2><p>{group.subject} · {group._count.members}/{group.capacity} {en ? "places" : "Plätze"}</p><p>{group.description}</p>
            {member?.owner ? <details><summary>{en ? "Manage group" : "Gruppe verwalten"}</summary>
              <form action={editGroup} className="stack">
                <input type="hidden" name="id" value={group.id} />
                <GroupFields en={en} group={group} />
                <button>{en ? "Save changes" : "Änderungen speichern"}</button>
              </form>
              <details className="mt-4"><summary>{en ? "Delete group" : "Gruppe löschen"}</summary>
                <form action={deleteGroup}><input type="hidden" name="id" value={group.id} /><button className="secondary">{en ? "Permanently delete group" : "Gruppe dauerhaft löschen"}</button></form>
              </details>
            </details>
            : <form action={changeMembership}><input type="hidden" name="id" value={group.id} /><button name="intent" value={member ? "leave" : "join"}>{member ? (en ? "Leave group" : "Gruppe verlassen") : (en ? "Join group" : "Gruppe beitreten")}</button></form>}
          </article>;
        })}
      </div>
    </div>;
  }
  if (section === "rooms") {
    const rooms = await listRooms(q);
    const now = Date.now();
    return <div className="stack">
      <h1>{en ? "Study rooms" : "Lernräume"}</h1>
      <form className="cluster"><label>{en ? "Room, location or postcode" : "Raum, Ort oder Postleitzahl"}<input name="q" defaultValue={q} maxLength={80} /></label><button>{en ? "Search" : "Suchen"}</button></form>
      {!rooms.length && <p>{en ? "No study rooms match this search." : "Für diese Suche sind derzeit keine Lernräume veröffentlicht."}</p>}
      <div className="grid">{rooms.map((room) => {
        const windows = room.availability.filter(({ start, end }) => end.getTime() - Math.max(start.getTime(), now) >= 15 * 60_000);
        return <article className="card stack break" key={room.id}>
          <h2>{room.name}</h2><p>{room.provider.name} · {room.location}</p><p>{en ? "Free · up to" : "Kostenlos · bis zu"} {room.capacity} {en ? "people" : "Personen"}</p>
          <p><strong>{en ? "Access" : "Zugang"}</strong> {room.access}</p>
          {!windows.length ? <p>{en ? "There are no bookable time slots." : "Derzeit sind keine buchbaren Zeitfenster verfügbar."}</p> : <>
            <p><strong>{en ? "Available time slots" : "Freigegebene Zeitfenster"}</strong></p>
            <ul>{windows.map((window, index) => <li key={index}>{berlinDate(window.start, en)} {en ? "to" : "bis"} {berlinDate(window.end, en)}</li>)}</ul>
            <details><summary>{en ? "Choose a booking time" : "Buchungszeit wählen"}</summary><BookingForm en={en} roomId={room.id} capacity={room.capacity} windows={windows} /></details>
          </>}
        </article>;
      })}</div>
    </div>;
  }
  if (section === "bookings" || section === "calendar") {
    const calendar = section === "calendar";
    const bookings = await db.roomBooking.findMany({
      where: { userId: user.id, ...(calendar ? { event: { isNot: null }, status: "CONFIRMED" as const } : {}) },
      orderBy: { start: calendar ? "asc" : "desc" }, take: 50, select: bookingDetails,
    });
    return <div className="stack">
      <h1>{calendar ? (en ? "Calendar" : "Kalender") : (en ? "My bookings" : "Meine Buchungen")}</h1>
      {calendar && <a className="button secondary" href="/api/calendar">{en ? "Export ICS" : "ICS exportieren"}</a>}
      {!bookings.length && <p>{calendar ? (en ? "Your calendar has no bookings yet." : "Dein Kalender enthält noch keine Buchungen.") : (en ? "You have not booked any rooms yet." : "Du hast noch keine Räume reserviert.")}</p>}
      {bookings.map((item) => <article className="card stack break" key={item.id}>
        <h2>{item.roomName}</h2><p>{statuses[item.status]} · {en ? "Free" : "Kostenlos"} · {item.providerName}</p>
        <dl><dt>{en ? "Booking reference" : "Buchungsnummer"}</dt><dd>{item.number}</dd><dt>{en ? "Time (Europe/Berlin)" : "Termin (Europe/Berlin)"}</dt><dd>{berlinDate(item.start, en)} {en ? "to" : "bis"} {berlinDate(item.end, en)}</dd>
          <dt>{en ? "Location" : "Ort"}</dt><dd>{item.location}</dd><dt>{en ? "Participants" : "Teilnehmende"}</dt><dd>{item.attendees}</dd><dt>{en ? "Access" : "Zugang"}</dt><dd>{item.access}</dd></dl>
        {item.status === "CONFIRMED" && item.start > new Date() && <CancelBooking en={en} id={item.id} />}
      </article>)}
    </div>;
  }
  notFound();
}
