import { headers } from "next/headers";
import { redirect } from "next/navigation";
import { auth } from "@benconnect/core/auth";

export async function account() {
  const requestHeaders = await headers();
  const session = await auth().api.getSession({ headers: requestHeaders });
  return session?.user.emailVerified ? session.user : null;
}

export async function requireAccount() {
  const user = await account();
  if (!user) redirect("/login");
  return user;
}
