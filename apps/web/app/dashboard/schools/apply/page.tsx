import { getLanguage } from "../../../../lib/language";
import Link from "next/link";
import { database } from "@benconnect/core/db";
import { requireAccount } from "../../../../lib/session";
import { submitSchoolApplication } from "./actions";

export const metadata = { title: "Schule beantragen" };

export default async function SchoolApplicationPage({ searchParams }: { searchParams: Promise<{ result?: string }> }) {
  const en = await getLanguage() === "en";
  const user = await requireAccount();
  const { result } = await searchParams;
  const application = await database().schoolApplication.findUnique({
    where: { userId: user.id },
    select: { name: true, status: true },
  });

  return <div className="stack narrow">
    <Link href="/dashboard/schools">{en ? "My schools" : "Meine Schulen"}</Link>
    <h1>{en ? "Apply for a school workspace" : "Schule beantragen"}</h1>
    {result === "invalid" && <p role="alert">{en ? "Check the details and confirm that you are authorized to represent the school." : "Prüfe die Angaben und bestätige, dass du die Schule vertreten darfst."}</p>}
    {result === "exists" && <p role="status">{en ? "Your account already has an open or approved school application." : "Für dein Konto liegt bereits ein offener oder genehmigter Schulantrag vor."}</p>}
    {application?.status === "PENDING" && <p>{en ? "Your application for " : "Dein Antrag für "}{application.name}{en ? " is under review." : " wird geprüft."}</p>}
    {application?.status === "APPROVED" && <p>{en ? "Your application for " : "Dein Antrag für "}{application.name}{en ? " was approved." : " wurde genehmigt."}{en ? " Open your workspace under My schools." : " Deinen Schulbereich findest du unter „Meine Schulen“."}</p>}
    {application?.status === "REJECTED" && <p>{en ? "Your last application was declined. You can apply again." : "Dein letzter Antrag wurde abgelehnt. Du kannst einen neuen Antrag einreichen."}</p>}
    {(!application || application.status === "REJECTED") && <form action={submitSchoolApplication} className="card stack">
      <label>{en ? "School name" : "Schulname"} <input name="name" required minLength={2} maxLength={120} /></label>
      <label>{en ? "School location" : "Ort der Schule"} <input name="location" required minLength={2} maxLength={120} /></label>
      <label>{en ? "Your role and intended use" : "Deine Rolle und der geplante Einsatz"}
        <textarea name="description" required minLength={10} maxLength={1000} />
      </label>
      <label><span><input name="authorized" type="checkbox" required /> {en ? "I am authorized to represent the school." : "Ich darf die Schule vertreten."}</span></label>
      <button>{en ? "Submit application" : "Antrag einreichen"}</button>
    </form>}
  </div>;
}
