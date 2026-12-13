import { randomUUID } from "node:crypto";
import type { Prisma } from "../generated/client";

export function canPrepareSchoolAccount() {
  return process.env.ENABLE_EMAIL_OTP === "true" && process.env.ENABLE_REGISTRATION === "true";
}

export async function prepareSchoolAccount(
  tx: Prisma.TransactionClient,
  schoolId: string,
  user: { name: string; email: string },
) {
  const userId = randomUUID();
  const created = await tx.user.createMany({ data: [{ ...user, id: userId }], skipDuplicates: true });
  if (!created.count) return null;
  await tx.schoolMember.create({ data: { schoolId, userId } });
  return userId;
}
