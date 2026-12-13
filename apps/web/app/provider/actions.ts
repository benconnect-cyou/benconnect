"use server";

import { z } from "zod";
import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { database } from "@benconnect/core/db";
import { requireAccount } from "../../lib/session";
import { providerAccess } from "../../lib/provider-access";
import { berlinInstant } from "../../lib/date";

const roomInput = z.object({
  providerId: z.uuid(), name: z.string().trim().min(2).max(100),
  location: z.string().trim().min(3).max(250), access: z.string().trim().min(5).max(1000),
  capacity: z.coerce.number().int().min(1).max(100), free: z.literal("on"),
  openAccess: z.literal("on"),
});

export async function createRoom(form: FormData) {
  const user = await requireAccount();
  const data = roomInput.safeParse(Object.fromEntries(form));
  if (!data.success) redirect("/provider?result=invalid");
  const { providerId, name, location, access, capacity } = data.data;
  const created = await database().$transaction(async (tx) => {
    const provider = await tx.roomProvider.findFirst({
      where: { id: providerId, ...await providerAccess(tx, user.id) }, select: { id: true },
    });
    if (!provider) return false;
    await tx.room.create({ data: { providerId, name, location, access, capacity, active: true } });
    return true;
  });
  redirect(`/provider?result=${created ? "created" : "denied"}`);
}

export async function addAvailability(form: FormData) {
  const user = await requireAccount();
  const roomId = z.uuid().safeParse(form.get("roomId"));
  const start = berlinInstant(String(form.get("start")));
  const end = berlinInstant(String(form.get("end")));
  if (!roomId.success || !start || !end || start <= new Date() || +end - +start < 15 * 60_000 || +end - +start > 86_400_000) {
    redirect("/provider?result=invalid");
  }
  const added = await database().$transaction(async (tx) => {
    await tx.$queryRaw`SELECT id FROM "Room" WHERE id = ${roomId.data} FOR UPDATE`;
    const room = await tx.room.findFirst({
      where: { id: roomId.data, active: true, provider: await providerAccess(tx, user.id) },
      select: { id: true },
    });
    if (!room) return false;
    await tx.roomAvailability.create({ data: { roomId: room.id, start, end } });
    return true;
  });
  if (!added) redirect("/provider?result=denied");
  revalidatePath("/provider");
  revalidatePath("/dashboard/rooms");
  redirect(`/provider?result=availability#room-${roomId.data}`);
}

export async function deactivateRoom(form: FormData) {
  const user = await requireAccount();
  const id = z.uuid().safeParse(form.get("roomId"));
  if (!id.success) redirect("/provider?result=invalid");
  const result = await database().$transaction(async (tx) => tx.room.updateMany({
    where: { id: id.data, provider: await providerAccess(tx, user.id) },
    data: { active: false },
  }));
  redirect(`/provider?result=${result.count ? "deactivated" : "denied"}`);
}

const renameInput = z.object({
  id: z.uuid(),
  name: roomInput.shape.name,
});

export async function renameRoom(form: FormData) {
  const user = await requireAccount();
  const parsed = renameInput.safeParse(Object.fromEntries(form));
  if (!parsed.success) redirect("/provider?result=invalid");
  const { id, name } = parsed.data;
  const changed = await database().$transaction(async (tx) => tx.room.updateMany({
    where: { id, provider: await providerAccess(tx, user.id) }, data: { name },
  }));
  if (!changed.count) redirect("/provider?result=denied");
  revalidatePath("/provider");
  revalidatePath("/dashboard/rooms");
  redirect(`/provider?result=renamed#room-${id}`);
}
