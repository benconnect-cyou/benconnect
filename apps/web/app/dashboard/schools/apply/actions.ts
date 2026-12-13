"use server";

import { randomUUID } from "node:crypto";
import { redirect } from "next/navigation";
import { z } from "zod";
import { database } from "@benconnect/core/db";
import { requireAccount } from "../../../../lib/session";

const input = z.object({
  name: z.string().trim().min(2).max(120),
  location: z.string().trim().min(2).max(120),
  description: z.string().trim().min(10).max(1000),
  authorized: z.literal("on"),
});

export async function submitSchoolApplication(form: FormData) {
  const user = await requireAccount();
  const parsed = input.safeParse(Object.fromEntries(form));
  if (!parsed.success) redirect("/dashboard/schools/apply?result=invalid");

  const { name, location, description } = parsed.data;
  const submitted = await database().$transaction(async (tx) => {
    await tx.$queryRaw`SELECT id FROM "User" WHERE id = ${user.id} FOR UPDATE`;
    const previous = await tx.schoolApplication.findUnique({ where: { userId: user.id }, select: { status: true } });
    if (previous && previous.status !== "REJECTED") return false;

    const data = { name, location, description, status: "PENDING" as const, submittedAt: new Date(), reviewedAt: null };
    await tx.schoolApplication.upsert({
      where: { userId: user.id },
      create: { ...data, userId: user.id },
      update: { ...data, id: randomUUID() },
    });
    return true;
  });

  redirect(`/dashboard/schools/apply?result=${submitted ? "submitted" : "exists"}`);
}
