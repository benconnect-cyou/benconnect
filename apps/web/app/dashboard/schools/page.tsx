import { getLanguage } from "../../../lib/language";
import Link from "next/link";
import { database } from "@benconnect/core/db";
import { requireAccount } from "../../../lib/session";

export default async function SchoolsPage() {
  const en = await getLanguage() === "en";
  const user = await requireAccount();
  const memberships = await database().schoolMember.findMany({
    where: { userId: user.id }, orderBy: { school: { name: "asc" } },
    select: { role: true, school: { select: { id: true, name: true } } },
  });

  return <div className="stack">
    <h1>{en ? "My schools" : "Meine Schulen"}</h1>
    <div><Link className="button secondary" href="/dashboard/schools/apply">{en ? "Apply for a school workspace" : "Schule beantragen"}</Link></div>
    {!memberships.length && <p>{en ? "Your account is not associated with a school yet." : "Dein Konto ist noch keiner Schule zugeordnet."}</p>}
    {memberships.map(({ school, role }) => <article key={school.id} className="card stack">
      <h2><Link href={`/dashboard/schools/${school.id}`}>{school.name}</Link></h2>
      <p>{role === "ADMIN" ? (en ? "School administrator" : "Schuladministration") : role === "TEACHER" ? (en ? "Teacher" : "Lehrkraft") : (en ? "Member" : "Mitglied")}</p>
    </article>)}
  </div>;
}
