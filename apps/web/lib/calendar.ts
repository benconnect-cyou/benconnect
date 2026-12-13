function text(value: string) {
  return value.replaceAll("\\", "\\\\").replace(/\r\n|\r|\n/g, "\\n").replaceAll(",", "\\,").replaceAll(";", "\\;");
}

function stamp(date: Date) {
  return date.toISOString().replace(/[-:]/g, "").replace(/\.\d{3}Z$/, "Z");
}

function fold(line: string) {
  let result = "";
  let bytes = 0;
  const encoder = new TextEncoder();
  for (const symbol of line) {
    const size = encoder.encode(symbol).length;
    if (bytes + size > 75) { result += "\r\n "; bytes = 1; }
    result += symbol;
    bytes += size;
  }
  return result;
}

export function bookingCalendar(events: {
  id: string;
  booking: { start: Date; end: Date; roomName: string; location: string; createdAt: Date };
}[], english = false) {
  return [
    "BEGIN:VCALENDAR", "VERSION:2.0", english ? "PRODID:-//BenConnect//Calendar//EN" : "PRODID:-//BenConnect//Kalender//DE",
    ...events.flatMap(({ id, booking }) => [
      "BEGIN:VEVENT", `UID:${id}@benconnect.cyou`, `DTSTAMP:${stamp(booking.createdAt)}`,
      `DTSTART:${stamp(booking.start)}`, `DTEND:${stamp(booking.end)}`,
      `SUMMARY:${text(booking.roomName)}`, `LOCATION:${text(booking.location)}`, "END:VEVENT",
    ]),
    "END:VCALENDAR", "",
  ].map(fold).join("\r\n");
}
