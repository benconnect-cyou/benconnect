import { cookies } from "next/headers";
import { languageCookie, parseLanguage, type Language } from "@benconnect/core/language";

export async function getLanguage(): Promise<Language> {
  return parseLanguage((await cookies()).get(languageCookie)?.value);
}
