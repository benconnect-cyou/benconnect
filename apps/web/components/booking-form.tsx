"use client";

import { useRef, useState, type ChangeEvent, type FormEvent } from "react";
import { useRouter } from "next/navigation";
import { berlinDate, berlinInputValue, berlinInstant } from "../lib/date";

function bookingErrors(en: boolean): Record<string, string> {
  return {
  room_unavailable: (en ? "The room is unavailable at this time or for this group size." : "Der Raum ist für diese Zeit oder Gruppengröße nicht verfügbar."),
  booking_limit: (en ? "You can have up to three upcoming bookings at a time." : "Du kannst bis zu drei künftige Reservierungen gleichzeitig haben."),
  outside_booking_window: (en ? "The booking must be within the next 60 days." : "Der Termin muss in den nächsten 60 Tagen liegen."),
  invalid_booking: (en ? "Choose a duration between 15 minutes and two hours." : "Wähle einen Zeitraum von 15 Minuten bis zwei Stunden."),
  booking_not_cancellable: (en ? "This booking can no longer be cancelled." : "Dieser Termin kann nicht mehr storniert werden."),
  };
}

export function BookingForm({ roomId, capacity, windows, en = false }: {
  roomId: string;
  capacity: number;
  en?: boolean;
  windows: { start: Date; end: Date }[];
}) {
  const errors = bookingErrors(en);
  const router = useRouter();
  const previous = useRef<{ signature: string; requestKey: string } | null>(null);
  const [feedback, setFeedback] = useState("");
  const [busy, setBusy] = useState(false);
  const [windowIndex, setWindowIndex] = useState("");
  const [startDate, setStartDate] = useState("");
  const [startTime, setStartTime] = useState("");
  const [duration, setDuration] = useState("60");
  const selected = windowIndex === "" ? undefined : windows[Number(windowIndex)];
  const start = berlinInstant(`${startDate}T${startTime}`);
  const maxDuration = selected && start && start >= selected.start
    ? Math.min(120, Math.floor((selected.end.getTime() - start.getTime()) / 60_000))
    : 120;
  const minutes = Number(duration);
  const end = start && Number.isInteger(minutes) && minutes >= 15 && minutes <= 120
    ? new Date(start.getTime() + minutes * 60_000) : null;

  function selectWindow(event: ChangeEvent<HTMLSelectElement>) {
    const value = event.target.value;
    const slot = value === "" ? undefined : windows[Number(value)];
    setWindowIndex(value);
    setFeedback("");
    if (!slot) {
      setStartDate("");
      setStartTime("");
      return;
    }
    const firstMinute = Math.max(Math.ceil(slot.start.getTime() / 60_000), Math.floor(Date.now() / 60_000) + 1);
    const latestStart = Math.floor(slot.end.getTime() / 60_000) - 15;
    // The repeated hour at the end of daylight saving time cannot be entered unambiguously.
    for (let minute = firstMinute; minute <= Math.min(latestStart, firstMinute + 120); minute++) {
      const value = berlinInputValue(new Date(minute * 60_000));
      if (!berlinInstant(value)) continue;
      const [date, time] = value.split("T");
      setStartDate(date);
      setStartTime(time);
      setDuration(String(Math.min(60, Math.floor(slot.end.getTime() / 60_000) - minute)));
      return;
    }
    setStartDate("");
    setStartTime("");
    setFeedback((en ? "There is no unambiguous start time in this slot. Choose another slot." : "Dieses Zeitfenster hat keine eindeutige, buchbare Startzeit. Wähle ein anderes Zeitfenster."));
  }

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const form = new FormData(event.currentTarget);
    if (!start) { setFeedback((en ? "Choose an unambiguous start time in the Europe/Berlin time zone." : "Wähle eine eindeutige Startzeit in der Zeitzone Europe/Berlin.")); return; }
    if (!end) { setFeedback(errors.invalid_booking); return; }
    if (start.getTime() <= Date.now()) { setFeedback((en ? "Choose a start time in the future." : "Wähle eine Startzeit in der Zukunft.")); return; }
    if (!selected || start < selected.start || end > selected.end) {
      setFeedback((en ? "The start and end must be within the same available time slot." : "Beginn und Ende müssen in dasselbe freigegebene Zeitfenster passen."));
      return;
    }
    const payload = { roomId, start: start.toISOString(), end: end.toISOString(), attendees: Number(form.get("attendees")) };
    const signature = JSON.stringify(payload);
    if (previous.current?.signature !== signature) previous.current = { signature, requestKey: crypto.randomUUID() };
    setBusy(true); setFeedback("");
    try {
      const response = await fetch("/api/v1/bookings", {
        method: "POST", headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ ...payload, requestKey: previous.current.requestKey }),
      });
      if (response.ok) { router.push("/dashboard/bookings"); router.refresh(); }
      else setFeedback(errors[(await response.json()).error.code] ?? (en ? "The booking could not be completed." : "Die Buchung konnte nicht abgeschlossen werden."));
    } catch {
      setFeedback((en ? "The connection was interrupted. You can resend the same request." : "Die Verbindung wurde unterbrochen. Du kannst dieselbe Anfrage erneut senden."));
    } finally { setBusy(false); }
  }

  return <form className="stack" onSubmit={submit}>
    <p className="muted">{en ? "Time in Europe/Berlin · 15 minutes to 2 hours" : "Uhrzeit in Europe/Berlin · 15 Minuten bis 2 Stunden"}</p>
    <label>{en ? "Available time slot" : "Freigegebenes Zeitfenster"}
      <select name="window" value={windowIndex} onChange={selectWindow} required>
        <option value="">{en ? "Choose a time slot" : "Zeitfenster auswählen"}</option>
        {windows.map((slot, index) => <option key={index} value={index}>
          {berlinDate(slot.start, en)} {en ? "to" : "bis"} {berlinDate(slot.end, en)}
        </option>)}
      </select>
    </label>
    {selected && <>
      <label>{en ? "Start date" : "Datum des Beginns"}<input type="date" name="startDate" value={startDate} onChange={(event) => {
        setStartDate(event.target.value); setFeedback("");
      }} required /></label>
      <label>{en ? "Start time in 24-hour format (HH:MM)" : "Beginn in 24-Stunden-Zeit (HH:MM)"}
        <input type="text" name="startTime" pattern="(?:[01][0-9]|2[0-3]):[0-5][0-9]" maxLength={5}
          value={startTime} onChange={(event) => { setStartTime(event.target.value); setFeedback(""); }} required />
      </label>
      <label>{en ? "Duration in minutes" : "Dauer in Minuten"}<input type="number" name="duration" min={15} max={Math.max(15, maxDuration)} step={1} value={duration} onChange={(event) => {
        setDuration(event.target.value); setFeedback("");
      }} required /></label>
      {start && end && <p aria-live="polite">
        <strong>{en ? "Booking time" : "Buchungszeit"}</strong> {berlinDate(start, en)}{en ? " to " : " Uhr bis "}{berlinDate(end, en)}{en ? "" : " Uhr"} (Europe/Berlin)
      </p>}
      <label>{en ? "Participants" : "Teilnehmende"}<input type="number" name="attendees" min={1} max={Math.min(capacity, 100)} defaultValue={1} required /></label>
      <button disabled={busy}>{busy ? (en ? "Booking…" : "Reservierung läuft …") : (en ? "Book for free" : "Kostenlos reservieren")}</button>
    </>}
    {feedback && <p role="alert" className="error">{feedback}</p>}
  </form>;
}

export function CancelBooking({ id, en = false }: { id: string; en?: boolean }) {
  const [busy, setBusy] = useState(false);
  const [feedback, setFeedback] = useState("");
  const errors = bookingErrors(en);
  const router = useRouter();
  return <div className="stack"><button type="button" className="secondary" disabled={busy} onClick={async () => {
    if (!window.confirm((en ? "Do you want to cancel this booking?" : "Möchtest du diese Reservierung stornieren?"))) return;
    setBusy(true); setFeedback("");
    try {
      const response = await fetch(`/api/v1/bookings/${id}/cancel`, { method: "POST" });
      if (response.ok) router.refresh();
      else setFeedback(errors[(await response.json()).error.code] ?? (en ? "The booking could not be cancelled." : "Die Stornierung ist fehlgeschlagen."));
    } catch { setFeedback((en ? "The connection was interrupted. Please try again." : "Die Verbindung wurde unterbrochen. Bitte versuche es erneut.")); }
    finally { setBusy(false); }
  }}>{busy ? (en ? "Cancelling…" : "Stornierung läuft …") : (en ? "Cancel booking" : "Reservierung stornieren")}</button>
  {feedback && <p role="alert" className="error">{feedback}</p>}</div>;
}
