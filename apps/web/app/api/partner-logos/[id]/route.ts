import { z } from "zod";
import { database } from "@benconnect/core/db";

export const dynamic = "force-dynamic";

export async function GET(_request: Request, { params }: { params: Promise<{ id: string }> }) {
  const id = z.uuid().safeParse((await params).id);
  const logo = id.success ? await database().partnerLogo.findFirst({
    where: { partnerId: id.data, partner: { published: true } },
    select: { data: true },
  }) : null;

  const headers = { "Cache-Control": "no-store", "X-Content-Type-Options": "nosniff" };
  if (!logo) return new Response(null, { status: 404, headers });
  return new Response(Uint8Array.from(logo.data), { headers: { ...headers, "Content-Type": "image/webp" } });
}
