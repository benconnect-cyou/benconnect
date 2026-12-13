import { z } from "zod";

const instant = z.iso.datetime({ offset: true }).transform((value) => new Date(value));

export const bookingInput = z.object({
  roomId: z.uuid(),
  requestKey: z.uuid(),
  start: instant,
  end: instant,
  attendees: z.number().int().min(1).max(100),
}).strict().refine(({ start, end }) => {
  const duration = end.getTime() - start.getTime();
  return duration >= 15 * 60_000 && duration <= 120 * 60_000;
});

export type BookingInput = z.output<typeof bookingInput>;
