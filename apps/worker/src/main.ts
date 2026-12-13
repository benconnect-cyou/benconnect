import { randomUUID } from "node:crypto";
import { setTimeout as pause } from "node:timers/promises";
import { database } from "@benconnect/core/db";
import { sendMail, mailConfig } from "@benconnect/core/mail";

mailConfig();
const db = database();
const dateOptions = { dateStyle: "full", timeStyle: "short", timeZone: "Europe/Berlin" } as const;
const formatters = { de: new Intl.DateTimeFormat("de-DE", dateOptions), en: new Intl.DateTimeFormat("en-GB", dateOptions) };
const domain = new URL(process.env.APP_ORIGIN ?? "http://localhost").hostname;
let running = true;
for (const signal of ["SIGTERM", "SIGINT"] as const) process.on(signal, () => { running = false; });

while (running) {
  try {
    const leaseToken = randomUUID();
    const [job] = await db.$queryRaw<{ bookingId: string; attempts: number; language: string }[]>`
      UPDATE "BookingMail"
      SET "leaseToken" = ${leaseToken}, "dueAt" = CURRENT_TIMESTAMP AT TIME ZONE 'UTC' + interval '5 minutes',
          "attempts" = "attempts" + 1
      WHERE "bookingId" = (
        SELECT "bookingId" FROM "BookingMail"
        WHERE "sentAt" IS NULL AND "dueAt" <= (CURRENT_TIMESTAMP AT TIME ZONE 'UTC')
        ORDER BY "dueAt" LIMIT 1 FOR UPDATE SKIP LOCKED
      ) RETURNING "bookingId", "attempts", "language"
    `;
    if (!job) { await pause(2000); continue; }
    const booking = await db.roomBooking.findUnique({
      where: { id: job.bookingId }, include: { user: { select: { email: true } } },
    });
    if (!booking || booking.status !== "CONFIRMED") {
      await db.bookingMail.deleteMany({ where: { bookingId: job.bookingId, leaseToken } });
      continue;
    }

    const where = { bookingId: job.bookingId, leaseToken };
    try {
      const en = job.language === "en";
      const formatter = formatters[en ? "en" : "de"];
      const text = en ? [
        `Booking reference: ${booking.number}`,
        `Room: ${booking.roomName} – ${booking.providerName}`,
        `Location: ${booking.location}`,
        `Start: ${formatter.format(booking.start)} (Europe/Berlin)`,
        `End: ${formatter.format(booking.end)} (Europe/Berlin)`,
        `Participants: ${booking.attendees}`,
        `Access: ${booking.access}`,
        `View or cancel your booking: ${process.env.APP_ORIGIN}/dashboard/bookings`,
      ] : [
        `Buchungsnummer: ${booking.number}`,
        `Raum: ${booking.roomName} – ${booking.providerName}`,
        `Ort: ${booking.location}`,
        `Beginn: ${formatter.format(booking.start)} (Europe/Berlin)`,
        `Ende: ${formatter.format(booking.end)} (Europe/Berlin)`,
        `Teilnehmende: ${booking.attendees}`,
        `Zugang: ${booking.access}`,
        `Buchung ansehen oder stornieren: ${process.env.APP_ORIGIN}/dashboard/bookings`,
      ];
      await sendMail(booking.user.email, en ? "BenConnect – Free room booking confirmed" : "BenConnect – Kostenlose Raumbuchung bestätigt",
        text.join("\n"), `<booking-${booking.id}@${domain}>`);
      await db.bookingMail.updateMany({ where, data: { sentAt: new Date(), leaseToken: null } });
    } catch {
      console.error(JSON.stringify({ event: "booking_mail_retry", attempts: job.attempts }));
      const delay = Math.min(60_000 * 2 ** Math.min(job.attempts, 10), 86_400_000);
      await db.bookingMail.updateMany({ where, data: { dueAt: new Date(Date.now() + delay), leaseToken: null } });
    }
  } catch {
    console.error(JSON.stringify({ event: "booking_worker_iteration_failed" }));
    await pause(5000);
  }
}

await db.$disconnect();
