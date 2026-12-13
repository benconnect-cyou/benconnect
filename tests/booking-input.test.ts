import { describe, expect, it } from "vitest";
import { bookingInput } from "../packages/core/src/booking-input";
import { berlinInstant } from "../apps/web/lib/date";
import { bookingCalendar } from "../apps/web/lib/calendar";

const request = {
  roomId: "123e4567-e89b-42d3-a456-426614174000",
  requestKey: "123e4567-e89b-42d3-a456-426614174001",
  start: "2026-12-10T14:30:00+01:00", end: "2026-12-10T15:30:00+01:00", attendees: 4,
};

describe("Buchungseingabe", () => {
  it("normalisiert den Offset und validiert die Dauer", () => {
    expect(bookingInput.parse(request).start.toISOString()).toBe("2026-12-10T13:30:00.000Z");
    expect(bookingInput.safeParse({ ...request, end: request.start }).success).toBe(false);
    expect(bookingInput.safeParse({ ...request, end: "2026-12-10T16:31:00+01:00" }).success).toBe(false);
  });
  it("verwirft zusätzliche Felder und falsche Teilnehmerzahlen", () => {
    expect(bookingInput.safeParse({ ...request, fee: 10 }).success).toBe(false);
    expect(bookingInput.safeParse({ ...request, attendees: 0 }).success).toBe(false);
  });
  it("weist ausgelassene und doppelte Zeitpunkte bei Zeitumstellung zurück", () => {
    expect(berlinInstant("2026-03-29T02:30")).toBeNull();
    expect(berlinInstant("2026-10-25T02:30")).toBeNull();
    expect(berlinInstant("2026-12-10T14:30")?.toISOString()).toBe("2026-12-10T13:30:00.000Z");
  });
  it("kodiert Zeilenumbrüche und Sonderzeichen in Kalendertext", () => {
    const booking = { ...bookingInput.parse(request), createdAt: new Date(0), roomName: "Raum\r\nEND:VEVENT", location: "Schule, Süd" };
    const ics = bookingCalendar([{ id: "example", booking }]);
    expect(ics).toContain("SUMMARY:Raum\\nEND:VEVENT\r\n");
    expect(ics).toContain("LOCATION:Schule\\, Süd\r\n");
    expect(ics).toContain("DTSTART:20261210T133000Z");
  });
});
