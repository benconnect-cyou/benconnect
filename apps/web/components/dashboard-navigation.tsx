"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { Building2, CalendarDays, CircleHelp, ClipboardList, Handshake, LayoutDashboard, MapPin, Settings, UsersRound } from "lucide-react";

const destinations = [
  { href: "/dashboard", de: "Übersicht", en: "Overview", Icon: LayoutDashboard },
  { href: "/dashboard/groups", de: "Lerngruppen", en: "Study groups", Icon: UsersRound },
  { href: "/dashboard/schools", de: "Meine Schulen", en: "My schools", Icon: Building2 },
  { href: "/dashboard/rooms", de: "Lernräume", en: "Study rooms", Icon: MapPin },
  { href: "/dashboard/bookings", de: "Meine Buchungen", en: "My bookings", Icon: ClipboardList },
  { href: "/dashboard/calendar", de: "Kalender", en: "Calendar", Icon: CalendarDays },
  { href: "/dashboard/settings", de: "Einstellungen", en: "Settings", Icon: Settings },
  { href: "/provider/apply", de: "Raumpartner werden", en: "Become a room provider", Icon: Handshake },
  { href: "/help", de: "Hilfe", en: "Help", Icon: CircleHelp },
];

export function DashboardNavigation({ english }: { english: boolean }) {
  const pathname = usePathname();
  return destinations.map(({ href, de, en, Icon }) =>
    <Link key={href} href={href} aria-current={pathname === href ? "page" : undefined}>
      <Icon size={17} aria-hidden="true" />
      {english ? en : de}
    </Link>);
}
