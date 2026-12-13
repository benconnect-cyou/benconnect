import { notFound } from "next/navigation";
import { database } from "@benconnect/core/db";
import { requireAccount } from "./session";

export async function requireAdminId() {
  const { id } = await requireAccount();
  const admin = await database().user.findFirst({
    where: { id, isAdmin: true, emailVerified: true },
    select: { id: true },
  });
  if (!admin) notFound();
  return admin.id;
}
