import { getLanguage } from "../../../../lib/language";
import Link from "next/link";
import { notFound } from "next/navigation";
import { z } from "zod";
import { canPrepareSchoolAccount } from "@benconnect/core/school-accounts";
import { database } from "@benconnect/core/db";
import { requireAccount } from "../../../../lib/session";
import { GroupFields } from "../../../../components/group-fields";
import { changeSchoolGroupMembership, manageSchool } from "../actions";



export default async function SchoolPage({ params, searchParams }: {
  params: Promise<{ id: string }>;
  searchParams: Promise<{ result?: string }>;
}) {
  const en = await getLanguage() === "en";
  const feedback: Record<string, string> = {
    saved: (en ? "Changes saved." : "Änderung gespeichert."), invalid: (en ? "Check the details you entered." : "Prüfe die Eingaben."), missing: (en ? "This entry is unavailable." : "Dieser Eintrag ist nicht verfügbar."),
    account: (en ? "There is no verified account for this email address." : "Für diese Adresse ist kein verifiziertes Konto verfügbar."), full: (en ? "This study group is full." : "Diese Lerngruppe ist bereits voll."),
    accountCreated: (en ? "School account created. The user can verify their address on the registration page." : "Schulkonto angelegt. Die Person kann es mit ihrer E-Mail-Adresse auf der Registrierungsseite bestätigen."),
    accountExists: (en ? "An account already exists for this address. You can add verified accounts as members." : "Für diese Adresse gibt es bereits ein Konto. Bestätigte Konten kannst du als Mitglied hinzufügen."),
    registrationClosed: (en ? "New school accounts cannot be verified right now." : "Neue Schulkonten können derzeit nicht bestätigt werden."),
    teacherHasClasses: (en ? "Transfer the classes to another teacher first." : "Übertrage die Klassen zuerst an eine andere Lehrkraft."),
    capacity: (en ? "Capacity cannot be lower than the current membership." : "Die Kapazität liegt unter der Mitgliederzahl."),
  };
  const user = await requireAccount();
  const id = z.uuid().safeParse((await params).id);
  if (!id.success) notFound();
  const db = database();
  const membership = await db.schoolMember.findUnique({
    where: { schoolId_userId: { schoolId: id.data, userId: user.id } },
    select: {
      role: true,
      school: {
        select: {
          name: true,
          groups: {
            orderBy: [{ createdAt: "desc" }, { id: "desc" }],
            select: {
              id: true, name: true, description: true, subject: true, capacity: true,
              _count: { select: { members: true } },
              members: { where: { userId: user.id }, select: { userId: true } },
            },
          },
        },
      },
    },
  });
  if (!membership) notFound();
  const schoolId = id.data;
  const { school } = membership;
  const isSchoolAdmin = membership.role === "ADMIN";
  const members = isSchoolAdmin ? await db.schoolMember.findMany({
    where: { schoolId, school: { members: { some: { userId: user.id, role: "ADMIN" } } } },
    orderBy: { user: { name: "asc" } },
    select: { role: true, user: { select: { id: true, name: true, emailVerified: true } } },
  }) : [];
  const { result } = await searchParams;
  const canPrepareAccount = canPrepareSchoolAccount();

  return <div className="stack">
    <Link href="/dashboard/schools">{en ? "My schools" : "Meine Schulen"}</Link>
    <h1>{school.name}</h1>
    <Link href={`/dashboard/schools/${schoolId}/classes`}>{en ? "Open classes" : "Klassen öffnen"}</Link>
    {result && Object.hasOwn(feedback, result) && <p role="status">{feedback[result]}</p>}
    {isSchoolAdmin && <section className="card stack">
      <h2>{en ? "Manage school" : "Schule verwalten"}</h2>
      <form action={manageSchool} className="stack">
        <input type="hidden" name="schoolId" value={schoolId} />
        <label>{en ? "School name" : "Schulname"} <input name="name" defaultValue={school.name} required minLength={2} maxLength={120} /></label>
        <button name="intent" value="rename">{en ? "Save school name" : "Schulname speichern"}</button>
      </form>
      <h2>{en ? "Members" : "Mitglieder"}</h2>
      {members.map(({ user: member, role }) => <div key={member.id}>
        <p>{member.name} · {role === "ADMIN" ? (en ? "School administrator" : "Schuladministration") : role === "TEACHER" ? (en ? "Teacher" : "Lehrkraft") : member.emailVerified ? (en ? "Member" : "Mitglied") : (en ? "Email verification pending" : "E-Mail-Bestätigung ausstehend")}</p>
        {role !== "ADMIN" && member.emailVerified && <form action={manageSchool}>
          <input type="hidden" name="schoolId" value={schoolId} />
          <input type="hidden" name="userId" value={member.id} />
          <button className="secondary" name="intent" value={role === "TEACHER" ? "revokeTeacher" : "grantTeacher"}>
            {role === "TEACHER" ? (en ? "Remove teacher permissions" : "Lehrkraftrechte entziehen") : (en ? "Assign teacher role" : "Als Lehrkraft einsetzen")}
          </button>
        </form>}
        {role === "MEMBER" && <form action={manageSchool}>
          <input type="hidden" name="schoolId" value={schoolId} />
          <input type="hidden" name="userId" value={member.id} />
          <button className="secondary" name="intent" value="removeMember">{en ? "Remove member" : "Mitglied entfernen"}</button>
        </form>}
      </div>)}
      <form action={manageSchool} className="stack">
        <input type="hidden" name="schoolId" value={schoolId} />
        <label>{en ? "Email address of a verified account" : "E-Mail eines verifizierten Kontos"} <input name="email" type="email" required maxLength={254} /></label>
        <button name="intent" value="addMember">{en ? "Add member" : "Mitglied hinzufügen"}</button>
      </form>
      {canPrepareAccount && <details>
        <summary>{en ? "Create a school account" : "Neues Schulkonto anlegen"}</summary>
        <form action={manageSchool} className="stack">
          <input type="hidden" name="schoolId" value={schoolId} />
          <p>{en ? "Share the registration link so the user can verify their email address and set a password." : "Gib der Person danach den Link zur Registrierung. Dort bestätigt sie die E-Mail-Adresse und legt ihr eigenes Passwort fest."}</p>
          <label>{en ? "Display name" : "Anzeigename"} <input name="name" required minLength={2} maxLength={60} /></label>
          <label>{en ? "Email address for the new account" : "E-Mail-Adresse des neuen Kontos"} <input name="email" type="email" required maxLength={254} /></label>
          <button name="intent" value="createMemberAccount">{en ? "Create school account" : "Schulkonto anlegen"}</button>
        </form>
        <Link href="/register">{en ? "Open registration" : "Zur Registrierungsseite"}</Link>
      </details>}
    </section>}
    <section className="card stack">
      <h2>{en ? "Private school study groups" : "Schulinterne Lerngruppen"}</h2>
      {isSchoolAdmin && <details>
        <summary>{en ? "Create a study group" : "Lerngruppe anlegen"}</summary>
        <form action={manageSchool} className="stack">
          <input type="hidden" name="schoolId" value={schoolId} />
          <GroupFields en={en} />
          <button name="intent" value="createGroup">{en ? "Create group" : "Gruppe erstellen"}</button>
        </form>
      </details>}
      {!school.groups.length && <p>{en ? "This school has no study groups yet." : "Für diese Schule gibt es noch keine Lerngruppen."}</p>}
      {school.groups.map((group) => <article key={group.id} className="card stack break">
        <h3>{group.name}</h3>
        <p>{group.subject} · {group._count.members}/{group.capacity} {en ? "places" : "Plätze"}</p>
        <p>{group.description}</p>
        <form action={changeSchoolGroupMembership}>
          <input type="hidden" name="schoolId" value={schoolId} />
          <input type="hidden" name="groupId" value={group.id} />
          <button name="intent" value={group.members.length ? "leave" : "join"}>
            {group.members.length ? (en ? "Leave group" : "Gruppe verlassen") : (en ? "Join group" : "Gruppe beitreten")}
          </button>
        </form>
        {isSchoolAdmin && <details>
          <summary>{en ? "Manage group" : "Gruppe verwalten"}</summary>
          <form action={manageSchool} className="stack">
            <input type="hidden" name="schoolId" value={schoolId} />
            <input type="hidden" name="groupId" value={group.id} />
            <GroupFields en={en} group={group} />
            <button name="intent" value="editGroup">{en ? "Save changes" : "Änderungen speichern"}</button>
          </form>
          <form action={manageSchool} className="mt-4">
            <input type="hidden" name="schoolId" value={schoolId} />
            <input type="hidden" name="groupId" value={group.id} />
            <button className="secondary" name="intent" value="deleteGroup">{en ? "Delete group" : "Gruppe löschen"}</button>
          </form>
        </details>}
      </article>)}
    </section>
  </div>;
}
