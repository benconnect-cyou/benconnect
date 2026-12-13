import { createHash } from "node:crypto";
import { z } from "zod";
import type { Prisma } from "../generated/client";
import { database } from "./db";

export const generationInput = z.strictObject({
  requestKey: z.uuid(),
  prompt: z.string().trim().min(1).max(4000),
});

export const generationCost = 1;
const reservationLifetime = 120_000;

export class WebsiteAiError extends Error {
  constructor(public code: string, public status: number) {
    super(code);
  }
}

async function lockWallet(tx: Prisma.TransactionClient, userId: string) {
  const [wallet] = await tx.$queryRaw<{ points: number }[]>`
    SELECT "points" FROM "TutorWallet" WHERE "userId" = ${userId} FOR UPDATE
  `;
  if (!wallet) throw new WebsiteAiError("tutor_required", 403);
  return wallet;
}

export async function registerTutor(userId: string) {
  return database().$transaction(async (tx) => {
    const user = await tx.user.findFirst({
      where: { id: userId, emailVerified: true }, select: { id: true },
    });
    if (!user) throw new WebsiteAiError("unauthenticated", 401);
    await tx.tutorWallet.createMany({ data: { userId }, skipDuplicates: true });
    return tx.tutorWallet.findUniqueOrThrow({ where: { userId }, select: { points: true } });
  });
}

export async function tutorBalance(userId: string) {
  const wallet = await database().tutorWallet.findUnique({ where: { userId }, select: { points: true } });
  if (!wallet) throw new WebsiteAiError("tutor_required", 403);
  return { ...wallet, generationCost };
}

export async function generateWebsite(
  userId: string,
  { requestKey, prompt }: z.infer<typeof generationInput>,
  getModel: () => (prompt: string) => Promise<string>,
) {
  const db = database();
  const key = { userId, requestKey };
  const where = { userId_requestKey: key };
  const promptHash = createHash("sha256").update(prompt).digest("hex");
  const reservation = await db.$transaction(async (tx) => {
    const wallet = await lockWallet(tx, userId);
    const now = new Date();
    const expired = await tx.websiteGeneration.updateMany({
      where: { userId, status: "RUNNING", expiresAt: { lte: now } },
      data: { status: "FAILED" },
    });
    const refund = expired.count * generationCost;
    if (refund) {
      await tx.tutorWallet.update({ where: { userId }, data: { points: { increment: refund } } });
    }
    const existing = await tx.websiteGeneration.findUnique({ where });
    if (existing) return { kind: "existing", run: existing } as const;
    if (wallet.points + refund < generationCost) return { kind: "insufficient" } as const;
    const model = getModel();
    await tx.websiteGeneration.create({
      data: { ...key, promptHash, expiresAt: new Date(+now + reservationLifetime) },
    });
    await tx.tutorWallet.update({ where: { userId }, data: { points: { decrement: generationCost } } });
    return { kind: "reserved", model } as const;
  });

  if (reservation.kind === "insufficient") throw new WebsiteAiError("insufficient_points", 409);
  if (reservation.kind === "existing") {
    const { run } = reservation;
    if (run.promptHash !== promptHash) throw new WebsiteAiError("request_key_conflict", 409);
    if (run.status === "RUNNING") throw new WebsiteAiError("generation_in_progress", 409);
    if (run.status === "FAILED") throw new WebsiteAiError("generation_failed", 502);
    return { html: run.html, created: false };
  }

  const html = await reservation.model(prompt).catch(() => null);
  const completed = await db.$transaction(async (tx) => {
    await lockWallet(tx, userId);
    const now = new Date();
    const success = html !== null && (await tx.websiteGeneration.updateMany({
      where: { ...key, status: "RUNNING", expiresAt: { gt: now } },
      data: { html, status: "SUCCEEDED" },
    })).count === 1;
    if (success) return true;
    const failed = await tx.websiteGeneration.updateMany({
      where: { ...key, status: "RUNNING" },
      data: { status: "FAILED" },
    });
    if (failed.count) {
      await tx.tutorWallet.update({ where: { userId }, data: { points: { increment: generationCost } } });
    }
    return false;
  });
  if (!completed) throw new WebsiteAiError("generation_failed", 502);
  return { html, created: true };
}
