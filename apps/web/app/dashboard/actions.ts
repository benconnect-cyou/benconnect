"use server";

import { z } from "zod";
import { redirect } from "next/navigation";
import { groupInput, groupMembership } from "@benconnect/core/groups";
import { database } from "@benconnect/core/db";
import { requireAccount } from "../../lib/session";

export async function createGroup(form: FormData) {
  const user = await requireAccount();
  const parsed = groupInput.safeParse(Object.fromEntries(form));
  if (!parsed.success) redirect("/dashboard/groups?result=invalid");
  await database().learningGroup.create({
    data: { ...parsed.data, members: { create: { userId: user.id, owner: true } } },
  });
  redirect("/dashboard/groups?result=created");
}

export async function changeMembership(form: FormData) {
  const user = await requireAccount();
  const id = z.uuid().safeParse(form.get("id"));
  const action = z.enum(["join", "leave"]).safeParse(form.get("intent"));
  if (!id.success || !action.success) redirect("/dashboard/groups?result=invalid");
  const result = await groupMembership(user.id, id.data, action.data === "join");
  redirect(`/dashboard/groups?result=${result === "ok" ? action.data : result}`);
}

export async function deleteGroup(form: FormData) {
  const user = await requireAccount();
  const id = z.uuid().safeParse(form.get("id"));
  if (!id.success) redirect("/dashboard/groups?result=invalid");
  const result = await database().learningGroup.deleteMany({
    where: { id: id.data, schoolId: null, members: { some: { userId: user.id, owner: true } } },
  });
  redirect(`/dashboard/groups?result=${result.count ? "deleted" : "missing"}`);
}

export async function editGroup(form: FormData) {
  const user = await requireAccount();
  const id = z.uuid().safeParse(form.get("id"));
  const data = groupInput.safeParse(Object.fromEntries(form));
  if (!id.success || !data.success) redirect("/dashboard/groups?result=invalid");
  const outcome = await database().$transaction(async (tx) => {
    await tx.$queryRaw`SELECT id FROM "LearningGroup" WHERE id = ${id.data} AND "schoolId" IS NULL FOR UPDATE`;
    const group = await tx.learningGroup.findFirst({
      where: { id: id.data, schoolId: null, members: { some: { userId: user.id, owner: true } } },
      select: { _count: { select: { members: true } } },
    });
    if (!group) return "missing";
    if (data.data.capacity < group._count.members) return "capacity";
    await tx.learningGroup.update({ where: { id: id.data }, data: data.data });
    return "edited";
  });
  redirect(`/dashboard/groups?result=${outcome}`);
}
