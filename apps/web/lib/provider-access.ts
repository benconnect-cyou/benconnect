import type { database } from "@benconnect/core/db";

type UserReader = Pick<ReturnType<typeof database>, "user">;

export async function providerAccess(db: UserReader, userId: string) {
  const admin = await db.user.findFirst({
    where: { id: userId, emailVerified: true, isAdmin: true }, select: { id: true },
  });
  return { verified: true, ...(admin ? {} : { members: { some: { userId } } }) };
}
