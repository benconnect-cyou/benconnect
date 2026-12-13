import { database } from "./db";

export function listRooms(query = "") {
  return database().room.findMany({
    where: {
      active: true, provider: { verified: true },
      ...(query ? { OR: [{ name: { contains: query, mode: "insensitive" } }, { location: { contains: query, mode: "insensitive" } }] } : {}),
    },
    select: {
      id: true, name: true, location: true, capacity: true, access: true,
      provider: { select: { name: true } },
      availability: {
        where: { end: { gt: new Date() } }, orderBy: [{ start: "asc" }, { id: "asc" }],
        select: { start: true, end: true },
      },
    },
    orderBy: [{ name: "asc" }, { id: "asc" }], take: 50,
  });
}
