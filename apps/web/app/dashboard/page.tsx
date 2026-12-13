import Link from "next/link";
import { ArrowRight, Settings2 } from "lucide-react";
import { database } from "@benconnect/core/db";
import { getLanguage } from "../../lib/language";
import { requireAccount } from "../../lib/session";
import { berlinDate } from "../../lib/date";

export default async function Dashboard() {
  const user = await requireAccount();
  const db = database();
  const [groups, bookings, access] = await Promise.all([
    db.groupMember.findMany({ where: { userId: user.id, group: { OR: [{ schoolId: null }, { school: { members: { some: { userId: user.id } } } }] } }, select: { group: { select: { id: true, name: true } } }, orderBy: { groupId: "asc" }, take: 10 }),
    db.roomBooking.findMany({ where: { userId: user.id, start: { gte: new Date() }, status: "CONFIRMED" }, select: { id: true, roomName: true, start: true }, orderBy: { start: "asc" }, take: 5 }),
    db.user.findUnique({ where: { id: user.id }, select: { isAdmin: true } }),
  ]);
  const en = await getLanguage() === "en";
  return <div className="stack">
    <h1 className="break">{en ? "Hello" : "Hallo"}, {user.name}</h1>
    {access?.isAdmin && <Link href="/admin" className="button secondary dashboard-shortcut"><Settings2 size={17} aria-hidden="true" />{en ? "Open administration" : "Verwaltung öffnen"}</Link>}
    <section className="card stack"><h2>{en ? "My study groups" : "Meine Lerngruppen"}</h2>
      {groups.length ? <ul>{groups.map(({ group }) => <li key={group.id}>{group.name}</li>)}</ul> : <p>{en ? "You have not joined any study groups yet." : "Du bist noch keiner Lerngruppe beigetreten."}</p>}
      <Link href="/dashboard/groups" className="button dashboard-shortcut">{en ? "Browse study groups" : "Lerngruppen ansehen"} <ArrowRight size={17} aria-hidden="true" /></Link>
    </section>
    <section className="card stack"><h2>{en ? "Upcoming bookings" : "Anstehende Reservierungen"}</h2>
      {bookings.length ? <ul>{bookings.map((booking) => <li key={booking.id}>{berlinDate(booking.start, en)} · {booking.roomName}</li>)}</ul> : <p>{en ? "You have no upcoming bookings." : "Du hast keine anstehenden Reservierungen."}</p>}
      <Link href="/dashboard/bookings" className="button dashboard-shortcut">{en ? "View my bookings" : "Meine Buchungen ansehen"} <ArrowRight size={17} aria-hidden="true" /></Link>
    </section>
  </div>;
}
