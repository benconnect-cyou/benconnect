import { randomUUID } from "node:crypto";
import { afterAll, beforeAll, expect, it } from "vitest";
import { database } from "../packages/core/src/db";
import { cancelBooking, reserveRoom } from "../packages/core/src/bookings";

const users = [randomUUID(), randomUUID()];
let providerId: string;
let roomId: string;
const start = new Date(Date.now() + 86_400_000);
const end = new Date(+start + 3_600_000);

beforeAll(async () => {
  const db = database();
  await db.user.createMany({ data: users.map((id) => ({ id, email: `${id}@example.test`, name: "Test", emailVerified: true })) });
  const provider = await db.roomProvider.create({ data: { name: "Sandbox", verified: true } });
  providerId = provider.id;
  const room = await db.room.create({
    data: {
      providerId, name: "Test", location: "Test", access: "Test", capacity: 8, active: true,
      availability: { create: { start, end } },
    },
  });
  roomId = room.id;
});

afterAll(async () => {
  const db = database();
  try {
    if (roomId) {
      await db.roomBooking.deleteMany({ where: { roomId } });
      await db.room.delete({ where: { id: roomId } });
    }
    if (providerId) await db.roomProvider.delete({ where: { id: providerId } });
    await db.user.deleteMany({ where: { id: { in: users } } });
  } finally {
    await db.$disconnect();
  }
});

it("serialisiert Konkurrenz, bewahrt Idempotenz, schützt Fremdzugriffe und gibt den Termin frei", async () => {
  const inputs = users.map(() => ({ roomId, start, end, requestKey: randomUUID(), attendees: 2 }));
  const results = await Promise.allSettled(users.map((user, index) => reserveRoom(user, inputs[index])));
  const winner = results.findIndex((result) => result.status === "fulfilled");
  expect(winner).toBeGreaterThanOrEqual(0);
  const loser = 1 - winner;
  expect(results[loser]).toMatchObject({ status: "rejected", reason: { code: "room_unavailable" } });
  const repeat = await reserveRoom(users[winner], inputs[winner]);
  expect(repeat.created).toBe(false);
  expect(await database().calendarEvent.count({ where: { bookingId: repeat.booking.id } })).toBe(1);
  expect(await database().bookingMail.count({ where: { bookingId: repeat.booking.id } })).toBe(1);
  await expect(cancelBooking(users[loser], repeat.booking.id)).rejects.toMatchObject({ code: "booking_not_found" });
  await cancelBooking(users[winner], repeat.booking.id);
  expect(await database().calendarEvent.count({ where: { bookingId: repeat.booking.id } })).toBe(0);
  expect((await reserveRoom(users[loser], inputs[loser])).created).toBe(true);
});
