import { getLanguage } from "../../../lib/language";
import { account } from "../../../lib/session";
import { bookingCalendar } from "../../../lib/calendar";
import { database } from "@benconnect/core/db";

export async function GET() {
  const user = await account();
  if (!user) return new Response(null, { status: 401 });
  const events = await database().calendarEvent.findMany({
    where: { booking: { userId: user.id, status: "CONFIRMED" } }, include: { booking: true },
    orderBy: { booking: { start: "asc" } },
  });

  return new Response(bookingCalendar(events, await getLanguage() === "en"), { headers: {
    "Content-Type": "text/calendar; charset=utf-8",
    "Content-Disposition": 'attachment; filename="benconnect.ics"',
    "Cache-Control": "private, no-store",
  } });
}
