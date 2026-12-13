import type { Metadata } from "next";
import Link from "next/link";
import { BookOpen, Globe2 } from "lucide-react";
import { MainNavigation } from "../components/main-navigation";
import { getLanguage } from "../lib/language";
import { setLanguage } from "./language-action";
import "./globals.css";

export async function generateMetadata(): Promise<Metadata> {
  const en = await getLanguage() === "en";
  return {
  metadataBase: new URL("https://benconnect.cyou"),
  title: { default: en ? "BenConnect – Learn together. Achieve more." : "BenConnect – Gemeinsam lernen. Mehr erreichen.", template: "%s · BenConnect" },
  description: en ? "Organize study groups and book free study rooms." : "Lerngruppen organisieren und kostenlose Lernräume reservieren.",
  openGraph: { type: "website", siteName: "BenConnect", locale: en ? "en_GB" : "de_DE" },
  };
}

export default async function Layout({ children }: { children: React.ReactNode }) {
  const language = await getLanguage();
  const en = language === "en";
  return (
    <html lang={language}>
      <body>
        <a className="skip" href="#main">{en ? "Skip to content" : "Zum Inhalt"}</a>
        <header className="bar">
          <div className="wrap cluster">
            <Link href="/" className="brand"><span className="mark"><BookOpen size={19} aria-hidden="true" /></span>BenConnect</Link>
            <MainNavigation english={en} />
            <form action={setLanguage} className="language-switch">
              <button name="language" value={en ? "de" : "en"} aria-label={en ? "Auf Deutsch wechseln" : "Switch to English"}>
                <Globe2 size={18} aria-hidden="true" /> {en ? "DE" : "EN"}
              </button>
            </form>
          </div>
        </header>
        <main className="wrap" id="main">{children}</main>
        <footer><nav aria-label={en ? "More pages" : "Weitere Seiten"} className="wrap cluster">
          <Link href="/about">{en ? "About" : "Über uns"}</Link><Link href="/providers">{en ? "Room providers" : "Raumpartner"}</Link><Link href="/partners">{en ? "Partners" : "Partner"}</Link>
          <Link href="/contact">{en ? "Contact" : "Kontakt"}</Link><Link href="/help">{en ? "Help" : "Hilfe"}</Link><Link href="/news">{en ? "News" : "Neuigkeiten"}</Link>
          <Link href="/changelog">Changelog</Link><Link href="/security">{en ? "Security" : "Sicherheit"}</Link>
          <Link href="/privacy">{en ? "Privacy" : "Datenschutz"}</Link><Link href="/imprint">{en ? "Legal notice" : "Impressum"}</Link><Link href="/terms">{en ? "Usage guidelines" : "Nutzungshinweise"}</Link>
        </nav></footer>
      </body>
    </html>
  );
}
