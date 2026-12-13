import Link from "next/link";
import { database } from "@benconnect/core/db";
import { requireAdminId } from "../../lib/admin";
import { berlinDate } from "../../lib/date";
import { administer } from "./actions";

const feedback: Record<string, string> = {
  lastSchoolAdmin: "Eine Schule braucht mindestens einen Schuladmin.",
  partnerExists: "Das Konto hat bereits einen Partnerzugang.",
  saved: "Änderung gespeichert.", missing: "Datensatz nicht verfügbar.", invalid: "Ungültige Eingabe.",
  exists: "Für diese E-Mail-Adresse existiert bereits ein Konto.", capacity: "Die Kapazität liegt unter der Mitgliederzahl.",
  self: "Diese Aktion ist für das eigene Konto gesperrt.", booking: "Diese Buchung kann nicht storniert werden.",
};

function Action({ id, intent, children }: { id: string; intent: string; children: string }) {
  return <form action={administer}>
    <input type="hidden" name="id" value={id} />
    <button name="intent" value={intent}>{children}</button>
  </form>;
}

function Rename({ id, intent, name, label, maxLength = 100 }: {
  id: string; intent: string; name: string; label: string; maxLength?: number;
}) {
  return <details>
    <summary>{label} ändern</summary>
    <form action={administer} className="stack">
      <input type="hidden" name="id" value={id} />
      <label>{label} <input name="name" defaultValue={name} required minLength={2} maxLength={maxLength} /></label>
      <button name="intent" value={intent}>{label} speichern</button>
    </form>
  </details>;
}

export const metadata = { title: "Verwaltung", robots: { index: false, follow: false } };

export default async function AdminPage({ searchParams }: { searchParams: Promise<{ result?: string }> }) {
  const adminId = await requireAdminId();
  const { result } = await searchParams;
  const db = database();
  const [users, groups, providers, rooms, schools, schoolApplications, applications, bookings] = await Promise.all([
    db.user.findMany({ orderBy: { email: "asc" }, select: { id: true, email: true, name: true, isAdmin: true, emailVerified: true } }),
    db.learningGroup.findMany({ orderBy: { name: "asc" }, select: { id: true, name: true, description: true, subject: true, capacity: true } }),
    db.roomProvider.findMany({ orderBy: { name: "asc" }, select: { id: true, name: true, verified: true, members: { select: { userId: true } } } }),
    db.room.findMany({ orderBy: { name: "asc" }, select: { id: true, name: true, active: true, provider: { select: { name: true } } } }),
    db.school.findMany({
      orderBy: { name: "asc" },
      select: {
        id: true, name: true, _count: { select: { members: true } },
        classes: { orderBy: { name: "asc" }, select: { id: true, name: true } },
      },
    }),
    db.schoolApplication.findMany({
      where: { status: "PENDING" }, orderBy: { submittedAt: "asc" },
      select: { id: true, name: true, location: true, description: true, user: { select: { email: true } } },
    }),
    db.partnerApplication.findMany({
      where: { status: "PENDING" }, orderBy: { submittedAt: "asc" },
      select: { id: true, organization: true, description: true, user: { select: { email: true } } },
    }),
    db.roomBooking.findMany({ orderBy: { start: "desc" }, select: { id: true, number: true, start: true, roomName: true, status: true } }),
  ]);
  return <div className="stack">
    <h1>Verwaltung</h1>
    <div className="cluster"><Link href="/dashboard">Zum Dashboard</Link><Link href="/admin/partners">Partnerprofile verwalten</Link></div>
    {result && Object.hasOwn(feedback, result) && <p role="status">{feedback[result]}</p>}
    <section className="card stack"><h2>Konten und Rechte</h2>
      <form action={administer} className="stack">
        <label>Name <input name="name" required minLength={2} maxLength={100} /></label>
        <label>Bestätigte E-Mail-Adresse <input name="email" type="email" required maxLength={254} /></label>
        <label>Startpasswort <input name="password" type="password" autoComplete="new-password" required minLength={12} maxLength={128} /></label>
        <button name="intent" value="createAccount">Bestätigtes Konto anlegen</button>
      </form>
      {users.map((user) => <div key={user.id}>
        <p>{user.name} · {user.email} · {user.isAdmin ? "Admin" : user.emailVerified ? "Bestätigt" : "Unbestätigt"}</p>
        <Rename id={user.id} intent="renameAccount" name={user.name} label="Anzeigename" />
        {user.id !== adminId && <>
          {user.emailVerified && <Action id={user.id} intent={user.isAdmin ? "revoke" : "grant"}>
            {user.isAdmin ? "Adminrechte entziehen" : "Adminrechte vergeben"}
          </Action>}
          <Action id={user.id} intent="sessions">Sitzungen beenden</Action>
        </>}
      </div>)}
    </section>
    <section className="card stack"><h2>Lerngruppen</h2>
      {groups.length ? groups.map((group) => <div key={group.id}><p>{group.name}</p>
        <details><summary>Gruppe bearbeiten</summary>
          <form action={administer} className="stack">
            <input type="hidden" name="id" value={group.id} />
            <label>Name <input name="name" defaultValue={group.name} required minLength={3} maxLength={80} /></label>
            <label>Fach <input name="subject" defaultValue={group.subject} required minLength={2} maxLength={60} /></label>
            <label>Beschreibung <textarea name="description" defaultValue={group.description} required minLength={10} maxLength={1000} /></label>
            <label>Kapazität <input name="capacity" type="number" defaultValue={group.capacity} required min={2} max={50} /></label>
            <button name="intent" value="editGroup">Speichern</button>
          </form>
        </details>
        <Action id={group.id} intent="deleteGroup">Gruppe löschen</Action>
      </div>) : <p>Keine Lerngruppen vorhanden.</p>}
    </section>
    <section className="card stack"><h2>Schulmandanten</h2>
      <form action={administer} className="stack">
        <label>Schulname <input name="name" required minLength={2} maxLength={120} /></label>
        <label>E-Mail des Schuladministrators <input name="administratorEmail" type="email" required maxLength={254} /></label>
        <button name="intent" value="createSchool">Schule anlegen</button>
      </form>
      {schools.map((school) => <div key={school.id} className="stack">
        <p>{school.name} · {school._count.members} Mitglieder</p>
        <Rename id={school.id} intent="renameSchool" name={school.name} label="Schulname" maxLength={120} />
        {!!school.classes.length && <details><summary>Klassennamen</summary>
          {school.classes.map((item) => <div key={item.id}>
            <p>{item.name}</p>
            <Rename id={item.id} intent="renameClass" name={item.name} label="Klassenname" maxLength={80} />
          </div>)}
        </details>}
        <form action={administer} className="stack">
          <input type="hidden" name="id" value={school.id} />
          <label>E-Mail eines verifizierten Kontos <input name="email" type="email" required maxLength={254} /></label>
          <button name="intent" value="addSchoolAdmin">Schuladmin hinzufügen</button>
          <button className="secondary" name="intent" value="removeSchoolAdmin">Schuladminrechte entziehen</button>
        </form>
      </div>)}
    </section>
    <section className="card stack"><h2>Offene Schulanträge</h2>
      {!schoolApplications.length && <p>Keine offenen Schulanträge.</p>}
      {schoolApplications.map((application) => <article key={application.id} className="stack">
        <h3>{application.name}</h3>
        <p className="break">{application.location} · {application.user.email}</p>
        <p className="break">{application.description}</p>
        <Action id={application.id} intent="approveSchool">Schulantrag genehmigen</Action>
        <Action id={application.id} intent="rejectSchool">Schulantrag ablehnen</Action>
      </article>)}
    </section>
    <section className="card stack"><h2>Offene Raumpartneranträge</h2>
      {!applications.length && <p>Keine offenen Anträge.</p>}
      {applications.map((application) => <article key={application.id} className="stack">
        <h3>{application.organization}</h3>
        <p className="break">{application.user.email}</p>
        <p className="break">{application.description}</p>
        <Action id={application.id} intent="approvePartner">Antrag genehmigen</Action>
        <Action id={application.id} intent="rejectPartner">Antrag ablehnen</Action>
      </article>)}
    </section>
    <section className="card stack"><h2>Raumpartner</h2>
      <form action={administer}>
        <label>Name <input name="name" required minLength={2} maxLength={100} /></label>
        <button name="intent" value="createProvider">Raumpartner anlegen</button>
      </form>
      {providers.map((provider) => <div key={provider.id}>
        <h3>{provider.name}</h3>
        <Rename id={provider.id} intent="renameProvider" name={provider.name} label="Name der Einrichtung" />
        <Action id={provider.id} intent={provider.verified ? "unverifyProvider" : "verifyProvider"}>
          {provider.verified ? "Verifizierung entziehen" : "Raumpartner verifizieren"}
        </Action>
        <form action={administer}>
          <input type="hidden" name="id" value={provider.id} />
          <label>Konto <select name="userId" required>
            {users.filter((user) => user.emailVerified).map((user) =>
              <option key={user.id} value={user.id}>{user.email}{provider.members.some(({ userId }) => userId === user.id) ? " · Mitglied" : ""}</option>)}
          </select></label>
          <button name="intent" value="addPartner">Zugang vergeben</button>
          <button name="intent" value="removePartner">Zugang entziehen</button>
        </form>
      </div>)}
      <Link href="/provider">Räume und Zeitfenster im Partnerportal verwalten</Link>
    </section>
    <section className="card stack"><h2>Räume</h2>
      {rooms.length ? rooms.map((room) => <div key={room.id}><p>{room.name} · {room.provider.name}</p>
        <Rename id={room.id} intent="renameRoom" name={room.name} label="Raumname" />
        <Action id={room.id} intent={room.active ? "deactivateRoom" : "activateRoom"}>
          {room.active ? "Raum deaktivieren" : "Raum aktivieren"}
        </Action>
      </div>) : <p>Keine Räume vorhanden.</p>}
    </section>
    <section className="card stack"><h2>Buchungen</h2>
      {bookings.length ? bookings.map((booking) => <div key={booking.id}>
        <p>{booking.roomName} · {berlinDate(booking.start)} · {booking.number} · {booking.status}</p>
        {booking.status === "CONFIRMED" && booking.start > new Date() &&
          <Action id={booking.id} intent="cancelBooking">Buchung stornieren</Action>}
      </div>) : <p>Keine Buchungen vorhanden.</p>}
    </section>
  </div>;
}
