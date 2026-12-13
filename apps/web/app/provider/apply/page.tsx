import { getLanguage } from "../../../lib/language";
import Link from "next/link";
import { database } from "@benconnect/core/db";
import { requireAccount } from "../../../lib/session";
import { submitPartnerApplication } from "./actions";

export const metadata = { title: "Raumpartner werden", robots: { index: false, follow: false } };

export default async function PartnerApplicationPage({ searchParams }: { searchParams: Promise<{ result?: string }> }) {
  const en = await getLanguage() === "en";
  const user = await requireAccount();
  const { result } = await searchParams;
  const db = database();
  const [application, membership] = await Promise.all([
    db.partnerApplication.findUnique({ where: { userId: user.id }, select: { organization: true, status: true } }),
    db.providerMember.findFirst({ where: { userId: user.id }, select: { providerId: true } }),
  ]);

  return <div className="stack narrow">
    <h1>{en ? "Become a room provider" : "Raumpartner werden"}</h1>
    <Link href="/provider">{en ? "Open provider portal" : "Zum Partnerportal"}</Link>
    {result === "invalid" && <p role="alert">{en ? "Check your details and confirm both statements." : "Prüfe deine Angaben und die beiden Bestätigungen."}</p>}
    {result === "exists" && <p role="status">{en ? "Your account already has an application or provider access." : "Für dein Konto liegt bereits ein Antrag oder Partnerzugang vor."}</p>}
    {application?.status === "PENDING" && <p role="status">{en ? "Your application for " : "Dein Antrag für "}{application.organization}{en ? " is under review." : " wird geprüft."}</p>}
    {application?.status === "APPROVED" && <p role="status">{en ? "Your application for " : "Dein Antrag für "}{application.organization}{en ? " was approved." : " wurde genehmigt."}</p>}
    {application?.status === "REJECTED" && <p>{en ? "Your last application was declined. You can apply again." : "Dein letzter Antrag wurde abgelehnt. Du kannst einen neuen Antrag einreichen."}</p>}
    {membership && !application && <p>{en ? "Your account is already linked to a room provider." : "Dein Konto hat bereits eine Partnerzuordnung."}</p>}
    {!membership && (!application || application.status === "REJECTED") &&
      <form action={submitPartnerApplication} className="card stack">
        <label>{en ? "Organization" : "Einrichtung"} <input name="organization" required minLength={2} maxLength={100} /></label>
        <label>{en ? "Which study rooms would you like to offer?" : "Welche Lernräume möchtet ihr anbieten?"}
          <textarea name="description" required minLength={10} maxLength={1000} />
        </label>
        <label><span><input name="authorized" type="checkbox" required /> {en ? "I am authorized to represent the organization." : "Ich darf die Einrichtung vertreten."}</span></label>
        <label><span><input name="free" type="checkbox" required /> {en ? "The study rooms will be offered free of charge." : "Die Lernräume werden kostenlos angeboten."}</span></label>
        <button>{en ? "Submit application" : "Antrag einreichen"}</button>
      </form>}
  </div>;
}
