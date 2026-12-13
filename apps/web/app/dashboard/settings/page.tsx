import { getLanguage } from "../../../lib/language";
import { headers } from "next/headers";
import { redirect } from "next/navigation";
import { auth } from "@benconnect/core/auth";
import { database } from "@benconnect/core/db";
import { berlinDate } from "../../../lib/date";
import { ChangePassword } from "../../../components/auth-form";
import { changeDisplayName, revokeDevice } from "./actions";

export default async function Settings({ searchParams }: { searchParams: Promise<{ name?: string }> }) {
  const en = await getLanguage() === "en";
  const requestHeaders = await headers();
  const current = await auth().api.getSession({ headers: requestHeaders });
  if (!current?.user.emailVerified) redirect("/login");
  const { name } = await searchParams;
  const sessions = await database().session.findMany({
    where: { userId: current.user.id, expiresAt: { gt: new Date() } },
    select: { id: true, userAgent: true, createdAt: true }, orderBy: { createdAt: "desc" },
  });
  return <div className="stack">
    <h1>{en ? "Settings" : "Einstellungen"}</h1>
    <section className="card stack">
      <h2>{en ? "Profile" : "Profil"}</h2>
      <form action={changeDisplayName} className="stack">
        <label>{en ? "Display name" : "Anzeigename"} <input name="name" defaultValue={current.user.name} required minLength={2} maxLength={100} /></label>
        <button>{en ? "Save display name" : "Namensänderung speichern"}</button>
      </form>
      {name === "saved" && <p role="status">{en ? "Display name saved." : "Anzeigename gespeichert."}</p>}
      {name === "invalid" && <p role="alert">{en ? "Your display name must be between 2 and 100 characters." : "Der Anzeigename muss 2 bis 100 Zeichen lang sein."}</p>}
    </section>
    <ChangePassword en={en} />
    <section className="stack"><h2>{en ? "Active sessions" : "Aktive Sitzungen"}</h2>
      {sessions.map((session) => <article className="card stack break" key={session.id}>
        <p>{session.userAgent?.slice(0, 180) || (en ? "Unknown browser" : "Unbekannter Browser")} · {en ? "Since" : "Seit"} {berlinDate(session.createdAt, en)}</p>
        {session.id === current.session.id ? <p>{en ? "Current session" : "Aktuelle Sitzung"}</p>
          : <form action={revokeDevice}><input type="hidden" name="id" value={session.id} /><button className="secondary">{en ? "Sign out this device" : "Gerät abmelden"}</button></form>}
      </article>)}
    </section>
  </div>;
}
