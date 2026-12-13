import { notFound, redirect } from "next/navigation";
import Link from "next/link";
import type { Metadata } from "next";
import { englishPages, englishSections } from "../../lib/content-en";
import { getLanguage } from "../../lib/language";
import { pageSections, pages } from "../../lib/content";
import { checkDatabase } from "../../lib/health";
import { account } from "../../lib/session";
import { PublishedPartners } from "../../components/published-partners";
import { AuthForm } from "../../components/auth-form";

type Props = { params: Promise<{ page: string }>; searchParams: Promise<{ token?: string }> };
const authPages = new Set(["login", "register", "forgot-password", "reset-password"]);

export async function generateMetadata({ params }: Props): Promise<Metadata> {
  const { page } = await params;
  if (!Object.hasOwn(pages, page)) notFound();
  return { title: await getLanguage() === "en" ? englishPages[page][0] : pages[page][0], robots: authPages.has(page) ? { index: false, follow: false } : undefined };
}

export default async function PublicPage({ params, searchParams }: Props) {
  const { page } = await params;
  if (!Object.hasOwn(pages, page)) notFound();
  if (page === "login" && await account()) redirect("/dashboard");
  const useCode = page === "register" && process.env.ENABLE_EMAIL_OTP === "true";
  const en = await getLanguage() === "en";
  const [title, description] = en ? englishPages[page] : pages[page];
  const status = page === "status" ? await checkDatabase() : null;
  return <div className="stack narrow">
    <h1>{title}</h1>
    <p>{useCode ? (en ? "You will receive a six-digit code by email." : "Du erhältst einen sechsstelligen Code per E-Mail.") : description}</p>
    {page === "partners" && <PublishedPartners english={en} />}
    {status && <div className="card"><strong>PostgreSQL</strong><p>{status.ready ? `Erreichbar · ${status.latencyMs} ms` : "Nicht erreichbar"}</p></div>}
    {authPages.has(page) && (page === "register" && process.env.ENABLE_REGISTRATION !== "true"
      ? <p>{en ? "Registration is currently closed." : "Die Registrierung ist derzeit geschlossen."} <Link href="/login">{en ? "Sign in" : "Zur Anmeldung"}</Link></p>
      : <AuthForm english={en} mode={page} useCode={useCode} token={page === "reset-password" ? (await searchParams).token : undefined} />)}
    {page === "rooms" && <Link className="button" href="/dashboard/rooms">{en ? "Find a room" : "Zur Raumsuche"}</Link>}
    {page === "providers" && <div className="cluster">
      <Link className="button" href="/provider/apply">{en ? "Become a room provider" : "Raumpartner werden"}</Link>
      <Link href="/provider">{en ? "Open the provider portal" : "Zum Partnerportal"}</Link>
    </div>}
    {page === "schools" && <div className="cluster">
      <Link className="button" href="/dashboard/schools/apply">{en ? "Apply for a school workspace" : "Schule beantragen"}</Link>
      <Link href="/dashboard/schools">{en ? "My schools" : "Meine Schulen"}</Link>
    </div>}
    {(en ? englishSections(page) : pageSections[page])?.map(({ heading, text, link }) => <section className="card stack" key={heading}>
      <h2>{heading}</h2>
      <p>{text}</p>
      {link && <Link href={link.href}>{link.label}</Link>}
    </section>)}
  </div>;
}
