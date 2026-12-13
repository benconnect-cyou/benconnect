"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { GraduationCap, Layers3, MapPin } from "lucide-react";
import { AccountLink } from "./auth-form";

const destinations = [
  { href: "/features", label: "Funktionen", english: "Features", Icon: Layers3 },
  { href: "/schools", label: "Schulen", english: "Schools", Icon: GraduationCap },
  { href: "/rooms", label: "Lernräume", english: "Study rooms", Icon: MapPin },
];

export function MainNavigation({ english }: { english: boolean }) {
  const pathname = usePathname();

  return <nav aria-label={english ? "Main navigation" : "Hauptnavigation"} className="main-nav">
    {destinations.map(({ href, label, english: translated, Icon }) =>
      <Link key={href} href={href} className="main-nav-link" aria-current={pathname === href ? "page" : undefined}>
        <Icon size={17} aria-hidden="true" />
        {english ? translated : label}
      </Link>
    )}
    <AccountLink english={english} />
  </nav>;
}
