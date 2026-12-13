import Link from "next/link";
import { database } from "@benconnect/core/db";
import { requireAdminId } from "../../../lib/admin";
import { managePartnerProfile } from "./actions";

export const metadata = { title: "Partnerprofile", robots: { index: false, follow: false } };

const feedback: Record<string, string> = {
  saved: "Änderung gespeichert.",
  invalid: "Prüfe Name, Beschreibung, Reihenfolge und den HTTPS-Link.",
  logo: "Das Logo muss eine gültige PNG-, JPEG- oder WebP-Datei bis 256 KB sein.",
  missing: "Dieses Partnerprofil ist nicht verfügbar.",
};

type Profile = { id: string; name: string; description: string; website: string | null; sortOrder: number };

function ProfileForm({ profile }: { profile?: Profile }) {
  return <form action={managePartnerProfile} className="stack">
    <input type="hidden" name="id" value={profile?.id ?? ""} />
    <label>Partnername <input name="name" defaultValue={profile?.name} minLength={2} maxLength={100} required /></label>
    <label>Kurzbeschreibung <textarea name="description" defaultValue={profile?.description} minLength={5} maxLength={500} required /></label>
    <label>Website (optional) <input type="url" name="website" defaultValue={profile?.website ?? ""} maxLength={500} /></label>
    <label>Reihenfolge <input type="number" name="sortOrder" min={1} max={1000} step={1} defaultValue={profile?.sortOrder ?? 1000} required /></label>
    <small>Kleinere Zahlen erscheinen zuerst. Bei gleicher Zahl entscheidet der Name.</small>
    <label>Logo (optional, PNG, JPEG oder WebP bis 256 KB)
      <input type="file" name="logo" accept="image/png,image/jpeg,image/webp" />
    </label>
    <button name="intent" value="save">{profile ? "Partnerprofil speichern" : "Partnerprofil anlegen"}</button>
  </form>;
}

export default async function PartnerProfilesPage({ searchParams }: { searchParams: Promise<{ result?: string }> }) {
  await requireAdminId();
  const { result } = await searchParams;
  const profiles = await database().partnerProfile.findMany({
    orderBy: [{ sortOrder: "asc" }, { name: "asc" }, { id: "asc" }],
    select: { id: true, name: true, description: true, website: true, published: true, sortOrder: true, logo: { select: { partnerId: true } } },
  });

  return <div className="stack narrow">
    <div className="cluster"><Link href="/admin">Zur Verwaltung</Link><Link href="/partners">Öffentliche Partnerseite</Link></div>
    <h1>Partnerprofile</h1>
    {result && Object.hasOwn(feedback, result) && <p role="status">{feedback[result]}</p>}
    <section className="card stack">
      <h2>Partner hinzufügen</h2>
      <ProfileForm />
    </section>
    {profiles.map((profile) => <article className="card stack break" key={profile.id}>
      <h2>{profile.name}</h2>
      <p>{profile.published ? "Veröffentlicht" : "Entwurf"}{profile.logo && " · Logo hinterlegt"} · Reihenfolge {profile.sortOrder}</p>
      <details>
        <summary>Partnerprofil bearbeiten</summary>
        <ProfileForm profile={profile} />
        {profile.logo && <form action={managePartnerProfile}>
          <input type="hidden" name="id" value={profile.id} />
          <button className="secondary" name="intent" value="removeLogo">Logo entfernen</button>
        </form>}
      </details>
      <form action={managePartnerProfile}>
        <input type="hidden" name="id" value={profile.id} />
        <button className={profile.published ? "secondary" : undefined} name="intent" value={profile.published ? "unpublish" : "publish"}>
          {profile.published ? "Profil ausblenden" : "Profil veröffentlichen"}
        </button>
      </form>
    </article>)}
  </div>;
}
