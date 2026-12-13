"use client";

import { emailOTPClient } from "better-auth/client/plugins";
import { createAuthClient } from "better-auth/react";
import { useState, type FormEvent } from "react";
import Link from "next/link";
import { usePathname } from "next/navigation";
import { LayoutDashboard, LogIn } from "lucide-react";

const client = createAuthClient({ plugins: [emailOTPClient()] });

export function AccountLink({ english }: { english: boolean }) {
  const { data: session, isPending } = client.useSession();
  const pathname = usePathname();
  if (isPending) return null;

  const signedIn = Boolean(session?.user.emailVerified);
  const href = signedIn ? "/dashboard" : "/login";
  const Icon = signedIn ? LayoutDashboard : LogIn;
  return <Link href={href} className="main-nav-link main-nav-account" aria-current={pathname === href ? "page" : undefined}>
    <Icon size={17} aria-hidden="true" />
    {signedIn ? "Dashboard" : english ? "Sign in" : "Anmelden"}
  </Link>;
}

export function AuthForm({ mode, token, useCode, english }: { mode: string; token?: string; useCode?: boolean; english: boolean }) {
  const [codeEmail, setCodeEmail] = useState("");
  const [feedback, setFeedback] = useState("");
  const [busy, setBusy] = useState(false);
  const [failed, setFailed] = useState(false);

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const form = new FormData(event.currentTarget);
    const email = codeEmail || String(form.get("email") ?? "");
    const password = String(form.get("password") ?? "");
    setBusy(true); setFeedback(""); setFailed(false);
    try {
      if (useCode) {
        if (codeEmail && (event.nativeEvent as SubmitEvent).submitter?.getAttribute("value") !== "resend") {
          const { error } = await client.emailOtp.resetPassword({ email, otp: String(form.get("otp") ?? "").trim(), password });
          if (error) throw Error();
          window.location.assign("/login");
          return;
        }
        if (!codeEmail) {
          const initialPassword = Array.from(crypto.getRandomValues(new Uint8Array(24)), (byte) => byte.toString(16).padStart(2, "0")).join("");
          const { error } = await client.signUp.email({ email, password: initialPassword, name: String(form.get("name") ?? "") });
          if (error) throw Error();
        }
        const { error } = await client.emailOtp.sendVerificationOtp({ email, type: "forget-password" });
        if (error) throw Error();
        setCodeEmail(email);
        setFeedback((english ? "If this address can be verified, you will receive a code by email." : "Wenn die Adresse bestätigt werden kann, erhältst du einen Code per E-Mail."));
        return;
      }
      if (mode === "login") {
        const { error } = await client.signIn.email({ email, password });
        if (error) throw Error();
        window.location.assign("/dashboard");
        return;
      }
      if (mode === "register") {
        const { error } = await client.signUp.email({ email, password, name: String(form.get("name") ?? ""), callbackURL: "/login" });
        if (error) throw Error();
        setFeedback((english ? "Check your email inbox." : "Bitte prüfe deinen E-Mail-Posteingang."));
      } else if (mode === "forgot-password") {
        const { error } = await client.requestPasswordReset({ email, redirectTo: "/reset-password" });
        if (error) throw Error();
        setFeedback((english ? "If an account exists, you will receive an email." : "Wenn ein passendes Konto existiert, erhältst du eine E-Mail."));
      } else if (token) {
        const { error } = await client.resetPassword({ newPassword: password, token });
        if (error) throw Error();
        window.location.assign("/login");
      }
    } catch {
      setFailed(true);
      setFeedback((english ? "Check your details and try again." : "Die Anfrage konnte nicht abgeschlossen werden. Prüfe deine Angaben und versuche es erneut."));
    } finally {
      setBusy(false);
    }
  }

  if (mode === "reset-password" && !token) return <p>{english ? "The link is missing or has expired. " : "Der Link fehlt oder ist abgelaufen. "}<Link href="/forgot-password">{english ? "Request a new link" : "Neuen Link anfordern"}</Link></p>;
  const labels: Record<string, string> = {
    login: (english ? "Sign in" : "Anmelden"), register: (english ? "Create an account" : "Konto erstellen"), "forgot-password": (english ? "Request a link" : "Link anfordern"), "reset-password": (english ? "Save password" : "Passwort speichern"),
  };
  if (useCode) return <form onSubmit={submit} className="card stack">
    {codeEmail ? <>
      <p className="break">{english ? "Code for " : "Code für "}{codeEmail}</p>
      <label>{english ? "Email code" : "E-Mail-Code"}<input name="otp" autoComplete="one-time-code" inputMode="numeric" pattern="[0-9]{6}" required /></label>
      <label>{english ? "New password" : "Neues Passwort"}<input name="password" type="password" autoComplete="new-password" minLength={12} maxLength={128} required /></label>
      <button disabled={busy}>{english ? "Verify account" : "Konto bestätigen"}</button>
      <button type="submit" value="resend" formNoValidate disabled={busy} className="secondary">{english ? "Send a new code" : "Neuen Code senden"}</button>
      <button type="button" onClick={() => { setCodeEmail(""); setFeedback(""); }} disabled={busy} className="secondary">{english ? "Use a different email address" : "Andere E-Mail-Adresse"}</button>
    </> : <>
      <label>{english ? "Display name" : "Anzeigename"}<input name="name" autoComplete="nickname" minLength={2} maxLength={60} required /></label>
      <label>{english ? "Email address" : "E-Mail-Adresse"}<input name="email" type="email" autoComplete="email" required /></label>
      <button disabled={busy}>{english ? "Send code" : "Code senden"}</button>
      <Link href="/login">{english ? "Sign in" : "Zur Anmeldung"}</Link>
    </>}
    {feedback && <p role={failed ? "alert" : "status"}>{feedback}</p>}
  </form>;

  return <form onSubmit={submit} className="card stack">
    {mode === "register" && <label>{english ? "Display name" : "Anzeigename"}<input name="name" autoComplete="nickname" minLength={2} maxLength={60} required /></label>}
    {mode !== "reset-password" && <label>{english ? "Email address" : "E-Mail-Adresse"}<input type="email" name="email" autoComplete="email" required /></label>}
    {mode !== "forgot-password" && <label>{english ? "Password" : "Passwort"}<input name="password" type="password" autoComplete={mode === "login" ? "current-password" : "new-password"} minLength={mode === "login" ? undefined : 12} maxLength={128} required /></label>}
    <button disabled={busy}>{busy ? (english ? "Please wait…" : "Bitte warten …") : labels[mode]}</button>
    {feedback && <p role={failed ? "alert" : "status"} className={failed ? "error" : ""}>{feedback}</p>}
    {mode === "login" && <div className="cluster"><Link href="/forgot-password">{english ? "Forgot your password?" : "Passwort vergessen?"}</Link><Link href="/register">{english ? "Create an account" : "Konto erstellen"}</Link></div>}
  </form>;
}

export function SignOut({ english = false }: { english?: boolean }) {
  const [failed, setFailed] = useState(false);
  const [busy, setBusy] = useState(false);
  return <div className="stack">
    <button type="button" className="secondary" disabled={busy} onClick={async () => {
      setBusy(true); setFailed(false);
      try {
        const { error } = await client.signOut();
        if (error) throw Error();
        window.location.assign("/login");
      } catch {
        setFailed(true); setBusy(false);
      }
    }}>Abmelden</button>
    {failed && <p role="alert">{english ? "Could not sign out. Please try again." : "Abmelden fehlgeschlagen. Bitte versuche es erneut."}</p>}
  </div>;
}

export function ChangePassword({ en = false }: { en?: boolean }) {
  const [busy, setBusy] = useState(false);
  const [feedback, setFeedback] = useState("");
  const [failed, setFailed] = useState(false);

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const element = event.currentTarget;
    const form = new FormData(element);
    setBusy(true); setFeedback(""); setFailed(false);
    try {
      const { error } = await client.changePassword({
        currentPassword: String(form.get("current")),
        newPassword: String(form.get("next")),
        revokeOtherSessions: true,
      });
      if (error) throw Error();
      element.reset();
      setFeedback((en ? "Password changed. Other sessions were signed out." : "Passwort geändert. Andere Sitzungen wurden abgemeldet."));
    } catch {
      setFailed(true);
      setFeedback((en ? "The password could not be changed." : "Das Passwort konnte nicht geändert werden."));
    } finally { setBusy(false); }
  }

  return <form className="card stack" onSubmit={submit}>
    <h2>{en ? "Change password" : "Passwort ändern"}</h2>
    <label>{en ? "Current password" : "Aktuelles Passwort"}<input name="current" type="password" autoComplete="current-password" maxLength={128} required /></label>
    <label>{en ? "New password" : "Neues Passwort"}<input name="next" type="password" autoComplete="new-password" minLength={12} maxLength={128} required /></label>
    <button disabled={busy}>{busy ? (en ? "Saving…" : "Wird gespeichert …") : (en ? "Save new password" : "Neues Passwort speichern")}</button>
    {feedback && <p role={failed ? "alert" : "status"}>{feedback}</p>}
  </form>;
}
