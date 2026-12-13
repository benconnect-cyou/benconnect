import type { Language } from "./language";
import type { Prisma } from "../generated/client";
import { database } from "./db";
import type { BookingInput } from "./booking-input";

export class BookingError extends Error {
  constructor(public readonly code: string, public readonly status = 409) {
    super(code);
  }
}

export const bookingDetails = {
  id: true, number: true, roomId: true, roomName: true, providerName: true,
  location: true, access: true, start: true, end: true, attendees: true, status: true,
} as const;

export async function reserveRoom(userId: string, input: BookingInput, language: Language = "de") {
  return database().$transaction(async (tx) => {
    await tx.$queryRaw`SELECT id FROM "User" WHERE id = ${userId} FOR UPDATE`;
    const previous = await tx.roomBooking.findUnique({
      where: { userId_requestKey: { userId, requestKey: input.requestKey } }, select: bookingDetails,
    });
    if (previous) {
      if (previous.roomId !== input.roomId || previous.attendees !== input.attendees ||
        +previous.start !== +input.start || +previous.end !== +input.end) {
        throw new BookingError("idempotency_conflict");
      }
      return { booking: previous, created: false };
    }

    const now = new Date();
    if (+input.start <= +now || +input.start > +now + 60 * 86_400_000) {
      throw new BookingError("outside_booking_window", 422);
    }
    if (await tx.roomBooking.count({ where: { userId, status: "CONFIRMED", end: { gt: now } } }) >= 3) {
      throw new BookingError("booking_limit");
    }

    await tx.$queryRaw`SELECT id FROM "Room" WHERE id = ${input.roomId} FOR UPDATE`;
    const room = await tx.room.findFirst({
      where: { id: input.roomId, active: true, provider: { verified: true } },
      include: { provider: { select: { name: true } } },
    });
    if (!room) throw new BookingError("room_not_found", 404);
    const availability = await tx.roomAvailability.findFirst({
      where: { roomId: room.id, start: { lte: input.start }, end: { gte: input.end } },
      select: { id: true },
    });
    if (!availability || input.attendees > room.capacity) throw new BookingError("room_unavailable");
    const overlap = await tx.roomBooking.findFirst({
      where: {
        roomId: room.id, status: { in: ["CONFIRMED", "HELD"] },
        start: { lt: input.end }, end: { gt: input.start },
      }, select: { id: true },
    });
    if (overlap) throw new BookingError("room_unavailable");

    const booking = await tx.roomBooking.create({
      data: {
        ...input, userId, roomName: room.name, providerName: room.provider.name,
        location: room.location, access: room.access,
        event: { create: {} }, outbox: { create: { language } },
      },
      select: bookingDetails,
    });
    return { booking, created: true };
  });
}

export async function cancelBooking(userId: string, id: string) {
  return database().$transaction((tx) => cancelBookingInTransaction(tx, userId, id));
}

export async function cancelBookingInTransaction(tx: Prisma.TransactionClient, userId: string, id: string) {
  const now = new Date();
  const changed = await tx.roomBooking.updateMany({
    where: { id, userId, status: "CONFIRMED", start: { gt: now } }, data: { status: "CANCELLED" },
  });
  if (!changed.count) {
    const existing = await tx.roomBooking.findFirst({ where: { id, userId }, select: { status: true } });
    if (!existing) throw new BookingError("booking_not_found", 404);
    if (existing.status === "CANCELLED") return;
    throw new BookingError("booking_not_cancellable");
  }
  await tx.calendarEvent.deleteMany({ where: { bookingId: id } });
  await tx.bookingMail.deleteMany({ where: { bookingId: id, sentAt: null } });
}
