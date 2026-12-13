const berlin = new Intl.DateTimeFormat("de-DE", { dateStyle: "medium", timeStyle: "short", timeZone: "Europe/Berlin" });
const englishBerlin = new Intl.DateTimeFormat("en-GB", { dateStyle: "medium", timeStyle: "short", timeZone: "Europe/Berlin" });
const local = new Intl.DateTimeFormat("sv-SE", {
  year: "numeric", month: "2-digit", day: "2-digit", hour: "2-digit", minute: "2-digit",
  hourCycle: "h23", timeZone: "Europe/Berlin",
});

export function berlinDate(date: Date, english = false) { return (english ? englishBerlin : berlin).format(date); }

export function berlinInputValue(date: Date) { return local.format(date).replace(" ", "T"); }

export function berlinInstant(value: string) {
  if (!/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}$/.test(value)) return null;
  const utc = Date.parse(`${value}Z`);
  if (!Number.isFinite(utc)) return null;
  const matching = [60, 120].map((offset) => new Date(utc - offset * 60_000))
    .filter((candidate) => berlinInputValue(candidate) === value);
  return matching.length === 1 ? matching[0] : null;
}
