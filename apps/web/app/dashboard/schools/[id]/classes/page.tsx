import { getLanguage } from "../../../../../lib/language";
import Link from "next/link";
import { notFound } from "next/navigation";
import { z } from "zod";
import { database } from "@benconnect/core/db";
import { canPrepareSchoolAccount } from "@benconnect/core/school-accounts";
import { requireAccount } from "../../../../../lib/session";
import { manageClass } from "./actions";



function ClassScope({ schoolId, classId }: { schoolId: string; classId: string }) {
  return <>
    <input type="hidden" name="schoolId" value={schoolId} />
    <input type="hidden" name="classId" value={classId} />
  </>;
}

export default async function ClassesPage({ params, searchParams }: {
  params: Promise<{ id: string }>;
  searchParams: Promise<{ result?: string }>;
}) {
  const en = await getLanguage() === "en";
  const messages: Record<string, string> = {
    saved: (en ? "Changes saved." : "Änderung gespeichert."),
    invalid: (en ? "Check the details you entered." : "Prüfe die Eingaben."),
    accountCreated: (en ? "School account created and assigned to the class. The user can verify it on the registration page." : "Schulkonto angelegt und der Klasse zugeordnet. Das Konto kann über die Registrierungsseite bestätigt werden."),
    accountExists: (en ? "An account already exists for this address. You can assign existing school members directly." : "Für diese Adresse gibt es bereits ein Konto. Schulmitglieder kannst du der Klasse direkt zuordnen."),
    memberMissing: (en ? "No eligible school member was found." : "Für diese Klasse ist kein passendes Schulmitglied verfügbar."),
    teacherMissing: (en ? "Choose a teacher or administrator from this school." : "Wähle eine Lehrkraft oder Schuladministration aus dieser Schule."),
    registrationClosed: (en ? "New accounts cannot be verified right now." : "Neue Konten können derzeit nicht bestätigt werden."),
  };
  const user = await requireAccount();
  const id = z.uuid().safeParse((await params).id);
  if (!id.success) notFound();
  const schoolId = id.data;
  const db = database();
  const membership = await db.schoolMember.findUnique({
    where: { schoolId_userId: { schoolId, userId: user.id } },
    select: { role: true, school: { select: { name: true } } },
  });
  if (!membership) notFound();

  const isAdmin = membership.role === "ADMIN";
  const isTeacher = membership.role === "TEACHER";
  const managesClasses = isAdmin || isTeacher;
  const actor = { userId: user.id, role: membership.role };
  const [classes, roster, teachers] = await Promise.all([
    db.schoolClass.findMany({
      where: {
        schoolId, school: { members: { some: actor } },
        ...(isAdmin ? {} : {
          OR: [
            { members: { some: { userId: user.id } } },
            ...(isTeacher ? [{ teacherId: user.id }] : []),
          ],
        }),
      },
      select: { id: true, name: true, teacherId: true, teacher: { select: { user: { select: { name: true } } } } },
      orderBy: [{ name: "asc" }, { id: "asc" }],
    }),
    managesClasses ? db.schoolClassMember.findMany({
      where: {
        schoolId,
        classroom: { school: { members: { some: actor } }, ...(isTeacher ? { teacherId: user.id } : {}) },
      },
      select: { classId: true, userId: true, member: { select: { user: { select: { name: true, emailVerified: true } } } } },
      orderBy: { member: { user: { name: "asc" } } },
    }) : [],
    isAdmin ? db.schoolMember.findMany({
      where: {
        schoolId, school: { members: { some: actor } }, role: { in: ["TEACHER", "ADMIN"] }, user: { emailVerified: true },
      },
      select: { userId: true, user: { select: { name: true } } },
      orderBy: { user: { name: "asc" } },
    }) : [],
  ]);
  const { result } = await searchParams;

  return <div className="stack">
    <Link href={`/dashboard/schools/${schoolId}`}>{membership.school.name}</Link>
    <h1>{en ? "Classes" : "Klassen"}</h1>
    {result && Object.hasOwn(messages, result) && <p role="status">{messages[result]}</p>}
    {managesClasses && <form action={manageClass} className="card stack">
      <input type="hidden" name="schoolId" value={schoolId} />
      <label>{en ? "Class name" : "Klassenname"} <input name="name" required minLength={2} maxLength={80} /></label>
      <button name="intent" value="createClass">{en ? "Create class" : "Klasse anlegen"}</button>
    </form>}
    {!classes.length && <p>{en ? "No classes have been assigned to your account yet." : "Deinem Konto sind noch keine Klassen zugeordnet."}</p>}
    {classes.map((classroom) => {
      const canManage = isAdmin || (isTeacher && classroom.teacherId === user.id);
      const members = roster.filter(({ classId }) => classId === classroom.id);
      return <article className="card stack" key={classroom.id} id={`class-${classroom.id}`}>
        <h2>{classroom.name}</h2>
        <p>{en ? "Teacher" : "Lehrkraft"} {classroom.teacher.user.name}</p>
        {canManage && <>
          <details>
            <summary>{en ? "Manage class" : "Klasse verwalten"}</summary>
            <form action={manageClass} className="stack">
              <ClassScope schoolId={schoolId} classId={classroom.id} />
              <label>{en ? "Class name" : "Klassenname"} <input name="name" defaultValue={classroom.name} required minLength={2} maxLength={80} /></label>
              <button name="intent" value="rename">{en ? "Save class name" : "Klassenname speichern"}</button>
            </form>
            {isAdmin && <form action={manageClass} className="stack">
              <ClassScope schoolId={schoolId} classId={classroom.id} />
              <label>{en ? "Class teacher" : "Verantwortliche Lehrkraft"} <select name="userId" defaultValue={classroom.teacherId} required>
                {teachers.map(({ userId, user: teacher }) => <option key={userId} value={userId}>{teacher.name}</option>)}
              </select></label>
              <button name="intent" value="transfer">{en ? "Transfer class" : "Klasse übertragen"}</button>
            </form>}
          </details>
          <h3>{en ? "Class members" : "Klassenmitglieder"}</h3>
          {!members.length && <p>{en ? "This class has no members yet." : "Dieser Klasse sind noch keine Mitglieder zugeordnet."}</p>}
          {members.map(({ userId, member: { user: student } }) => <div key={userId}>
            <p>{student.name}{!student.emailVerified && (en ? " · Email verification pending" : " · E-Mail-Bestätigung ausstehend")}</p>
            <form action={manageClass}>
              <ClassScope schoolId={schoolId} classId={classroom.id} />
              <input type="hidden" name="userId" value={userId} />
              <button className="secondary" name="intent" value="removeMember">{en ? "Remove from class" : "Aus der Klasse entfernen"}</button>
            </form>
          </div>)}
          <details>
            <summary>{en ? "Add a school member" : "Schulmitglied zuordnen"}</summary>
            <form action={manageClass} className="stack">
              <ClassScope schoolId={schoolId} classId={classroom.id} />
              <label>{en ? "School member’s email address" : "E-Mail des Schulmitglieds"} <input name="email" type="email" required maxLength={254} /></label>
              <button name="intent" value="addMember">{en ? "Assign to class" : "Der Klasse zuordnen"}</button>
            </form>
          </details>
          {canPrepareSchoolAccount() && <details>
            <summary>{en ? "Create a new account for the class" : "Neues Konto für die Klasse anlegen"}</summary>
            <form action={manageClass} className="stack">
              <ClassScope schoolId={schoolId} classId={classroom.id} />
              <p>{en ? "Share the registration link so the user can request a code and set their own password." : "Teile anschließend den Registrierungslink. Die Person fordert dort den E-Mail-Code an und legt ihr Passwort selbst fest."}</p>
              <label>{en ? "Display name" : "Anzeigename"} <input name="name" required minLength={2} maxLength={60} /></label>
              <label>{en ? "Email address for the new account" : "E-Mail-Adresse des neuen Kontos"} <input name="email" type="email" required maxLength={254} /></label>
              <button name="intent" value="createAccount">{en ? "Create account for class" : "Konto für die Klasse anlegen"}</button>
            </form>
            <Link href="/register">{en ? "Open registration" : "Zur Registrierungsseite"}</Link>
          </details>}
        </>}
      </article>;
    })}
  </div>;
}
