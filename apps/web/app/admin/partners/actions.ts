"use server";

import { notFound, redirect } from "next/navigation";
import { revalidatePath } from "next/cache";
import sharp from "sharp";
import { z } from "zod";
import { database } from "@benconnect/core/db";
import { requireAdminId } from "../../../lib/admin";

const adminPath = "/admin/partners";
const limits = 256 * 1024;
const website = z.string().trim().max(500).refine((value) => {
  if (!value) return true;
  try {
    const url = new URL(value);
    return url.protocol === "https:" && Boolean(url.hostname) && !url.username && !url.password;
  } catch {
    return false;
  }
});

const command = z.discriminatedUnion("intent", [
  z.object({
    intent: z.literal("save"),
    id: z.union([z.literal(""), z.uuid()]),
    name: z.string().trim().min(2).max(100),
    description: z.string().trim().min(5).max(500),
    website,
    sortOrder: z.coerce.number().int().min(1).max(1000),
  }),
  z.object({ id: z.uuid(), intent: z.enum(["publish", "unpublish", "removeLogo"]) }),
]);

async function normalizeLogo(file: File) {
  if (file.size > limits || !["image/png", "image/jpeg", "image/webp"].includes(file.type)) return null;
  try {
    const bytes = Buffer.from(await file.arrayBuffer());
    const validHeader = bytes.subarray(0, 8).toString("hex") === "89504e470d0a1a0a"
      || bytes.subarray(0, 3).toString("hex") === "ffd8ff"
      || (bytes.toString("ascii", 0, 4) === "RIFF" && bytes.toString("ascii", 8, 12) === "WEBP");
    if (!validHeader) return null;
    const image = sharp(bytes, { limitInputPixels: 4_000_000, failOn: "warning" });
    const { format, pages } = await image.metadata();
    if (!format || !["png", "jpeg", "webp"].includes(format) || (pages ?? 1) > 1) return null;
    const normalized = await image.autoOrient().resize({ width: 640, height: 320, fit: "inside", withoutEnlargement: true }).webp({ quality: 85 }).toBuffer();
    return Uint8Array.from(normalized);
  } catch {
    return null;
  }
}

export async function managePartnerProfile(form: FormData) {
  const adminId = await requireAdminId();
  const parsed = command.safeParse(Object.fromEntries(form));
  if (!parsed.success) redirect(`${adminPath}?result=invalid`);
  const data = parsed.data;

  let logo: Uint8Array<ArrayBuffer> | null = null;
  const file = form.get("logo");
  if (data.intent === "save" && file instanceof File && file.size) {
    logo = await normalizeLogo(file);
    if (!logo) redirect(`${adminPath}?result=logo`);
  }

  const result = await database().$transaction(async (tx) => {
    await tx.$queryRaw`SELECT id FROM "User" WHERE id = ${adminId} FOR UPDATE`;
    if (!await tx.user.findFirst({ where: { id: adminId, isAdmin: true, emailVerified: true }, select: { id: true } })) notFound();

    if (data.intent === "save") {
      const profile = { name: data.name, description: data.description, website: data.website || null, sortOrder: data.sortOrder };
      const entry = data.id
        ? await tx.partnerProfile.updateManyAndReturn({ where: { id: data.id }, data: profile, select: { id: true } })
        : [await tx.partnerProfile.create({ data: profile, select: { id: true } })];
      const id = entry[0]?.id;
      if (!id) return "missing";
      if (logo) {
        await tx.partnerLogo.upsert({ where: { partnerId: id }, create: { partnerId: id, data: logo }, update: { data: logo } });
      }
      return "saved";
    }
    if (data.intent === "removeLogo") {
      await tx.partnerLogo.deleteMany({ where: { partnerId: data.id } });
      return "saved";
    }
    const changed = await tx.partnerProfile.updateMany({ where: { id: data.id }, data: { published: data.intent === "publish" } });
    return changed.count ? "saved" : "missing";
  });
  revalidatePath("/partners");
  redirect(`${adminPath}?result=${result}`);
}
