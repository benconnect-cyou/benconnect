import type { Metadata } from "next";
import { DashboardNavigation } from "../../components/dashboard-navigation";
import { getLanguage } from "../../lib/language";
import { requireAccount } from "../../lib/session";
import { SignOut } from "../../components/auth-form";

export const metadata: Metadata = { robots: { index: false, follow: false } };
export const dynamic = "force-dynamic";

export default async function DashboardLayout({ children }: { children: React.ReactNode }) {
  await requireAccount();
  const en = await getLanguage() === "en";
  return <div className="shell">
    <details open className="card"><summary>Dashboard</summary>
      <nav aria-label={en ? "Dashboard navigation" : "Dashboard-Navigation"} className="stack">
        <DashboardNavigation english={en} />
        <SignOut english={en} />
      </nav>
    </details>
    <div>{children}</div>
  </div>;
}
