"use server";

import { cookies } from "next/headers";
import { languageCookie } from "@benconnect/core/language";

export async function setLanguage(form: FormData) {
  const language = form.get("language");
  if (language !== "de" && language !== "en") return;
  (await cookies()).set(languageCookie, language, {
    path: "/", sameSite: "lax", httpOnly: true, secure: process.env.APP_ORIGIN?.startsWith("https:"),
    maxAge: 60 * 60 * 24 * 365,
  });
}
