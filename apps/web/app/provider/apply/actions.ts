"use server";

import { redirect } from "next/navigation";
import { randomUUID } from "node:crypto";
import { z } from "zod";
import { database } from "@benconnect/core/db";
import { requireAccount } from "../../../lib/session";

const input = z.object({
  organization: z.string().trim().min(2).max(100),
  description: z.string().trim().min(10).max(1000),
  authorized: z.literal("on"),
  free: z.literal("on"),
});

export async function submitPartnerApplication(form: FormData) {
  const user = await requireAccount();
  const parsed = input.safeParse(Object.fromEntries(form));
  if (!parsed.success) redirect("/provider/apply?result=invalid");
  const { organization, description } = parsed.data;

  const submitted = await database().$transaction(async (tx) => {
    await tx.$queryRaw`SELECT id FROM "User" WHERE id = ${user.id} FOR UPDATE`;
    if (await tx.providerMember.findFirst({ where: { userId: user.id }, select: { userId: true } })) return false;
    const application = await tx.partnerApplication.findUnique({ where: { userId: user.id }, select: { status: true } });
    if (application && application.status !== "REJECTED") return false;
    const data = { organization, description, status: "PENDING" as const, submittedAt: new Date(), reviewedAt: null };
    await tx.partnerApplication.upsert({ where: { userId: user.id }, create: { ...data, userId: user.id }, update: { ...data, id: randomUUID() } });
    return true;
  });

  redirect(`/provider/apply?result=${submitted ? "submitted" : "exists"}`);
}
