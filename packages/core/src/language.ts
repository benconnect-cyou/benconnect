export type Language = "de" | "en";
export const languageCookie = "benconnect-language";

export function parseLanguage(value: string | undefined): Language {
  return value === "en" ? "en" : "de";
}

export function languageFromHeaders(headers?: Headers): Language {
  const match = headers?.get("cookie")?.match(new RegExp(`(?:^|;\\s*)${languageCookie}=([^;]*)`));
  return parseLanguage(match?.[1]);
}
