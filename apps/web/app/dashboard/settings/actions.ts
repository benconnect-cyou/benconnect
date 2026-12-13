"use server";

import { revalidatePath } from "next/cache";
import { headers } from "next/headers";
import { redirect } from "next/navigation";
import { z } from "zod";
import { auth } from "@benconnect/core/auth";
import { database } from "@benconnect/core/db";
import { requireAccount } from "../../../lib/session";

export async function revokeDevice(form: FormData) {
  const session = await auth().api.getSession({ headers: await headers() });
  if (!session?.user.emailVerified) redirect("/login");
  const id = z.string().min(1).max(128).safeParse(form.get("id"));
  if (id.success && id.data !== session.session.id) {
    await database().session.deleteMany({ where: { id: id.data, userId: session.user.id } });
  }
  redirect("/dashboard/settings");
}

export async function changeDisplayName(form: FormData) {
  const user = await requireAccount();
  const name = z.string().trim().min(2).max(100).safeParse(form.get("name"));
  if (!name.success) redirect("/dashboard/settings?name=invalid");

  await database().user.update({ where: { id: user.id }, data: { name: name.data } });
  revalidatePath("/dashboard");
  redirect("/dashboard/settings?name=saved");
}
