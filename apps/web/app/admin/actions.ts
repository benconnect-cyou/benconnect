"use server";

import { revalidatePath } from "next/cache";
import { notFound, redirect } from "next/navigation";
import { randomUUID } from "node:crypto";
import { z } from "zod";
import { BookingError, cancelBookingInTransaction } from "@benconnect/core/bookings";
import { hashPassword } from "@benconnect/core/auth";
import { groupInput } from "@benconnect/core/groups";
import { database } from "@benconnect/core/db";
import { requireAdminId } from "../../lib/admin";

const recordId = z.string().min(1).max(128);
const command = z.discriminatedUnion("intent", [
  z.object({ intent: z.enum(["grant", "revoke", "sessions", "deleteGroup", "activateRoom", "deactivateRoom",
    "verifyProvider", "unverifyProvider", "cancelBooking", "approvePartner", "rejectPartner", "approveSchool", "rejectSchool"]), id: recordId }),
  z.object({
    intent: z.enum(["renameAccount", "renameProvider", "renameRoom"]),
    id: recordId, name: z.string().trim().min(2).max(100),
  }),
  z.object({ intent: z.literal("renameSchool"), id: z.uuid(), name: z.string().trim().min(2).max(120) }),
  z.object({ intent: z.literal("renameClass"), id: z.uuid(), name: z.string().trim().min(2).max(80) }),
  groupInput.extend({ intent: z.literal("editGroup"), id: recordId }),
  z.object({
    intent: z.literal("createAccount"), name: z.string().trim().min(2).max(100),
    email: z.email().max(254).transform((email) => email.toLowerCase()),
    password: z.string().min(12).max(128),
  }),
  z.object({
    intent: z.literal("createSchool"), name: z.string().trim().min(2).max(120),
    administratorEmail: z.email().max(254).transform((email) => email.toLowerCase()),
  }),
  z.object({ intent: z.enum(["addSchoolAdmin", "removeSchoolAdmin"]), id: z.uuid(), email: z.email().max(254).transform((email) => email.toLowerCase()) }),
  z.object({ intent: z.literal("createProvider"), name: z.string().trim().min(2).max(100) }),
  z.object({ intent: z.enum(["addPartner", "removePartner"]), id: recordId, userId: recordId }),
]);

export async function administer(form: FormData) {
  const adminId = await requireAdminId();
  const parsed = command.safeParse(Object.fromEntries(form));
  if (!parsed.success) redirect("/admin?result=invalid");
  const data = parsed.data;
  const digest = data.intent === "createAccount" ? await hashPassword(data.password) : undefined;

  const outcome = await database().$transaction(async (tx) => {
    // Serialize administrative writes with role changes and recheck the session owner.
    await tx.$executeRaw`SELECT pg_advisory_xact_lock(718361922)`;
    const admin = await tx.user.findFirst({
      where: { id: adminId, isAdmin: true, emailVerified: true }, select: { id: true },
    });
    if (!admin) notFound();

    switch (data.intent) {
      case "grant":
      case "revoke":
        if (data.id === adminId && data.intent === "revoke") return "self";
        return (await tx.user.updateMany({
          where: { id: data.id, ...(data.intent === "grant" ? { emailVerified: true } : {}) },
          data: { isAdmin: data.intent === "grant" },
        })).count ? "saved" : "missing";
      case "sessions":
        if (data.id === adminId) return "self";
        await tx.session.deleteMany({ where: { userId: data.id } });
        return "saved";
      case "renameAccount":
        return (await tx.user.updateMany({ where: { id: data.id }, data: { name: data.name } })).count ? "saved" : "missing";
      case "renameProvider":
        return (await tx.roomProvider.updateMany({ where: { id: data.id }, data: { name: data.name } })).count ? "saved" : "missing";
      case "renameRoom":
        return (await tx.room.updateMany({ where: { id: data.id }, data: { name: data.name } })).count ? "saved" : "missing";
      case "renameSchool":
        return (await tx.school.updateMany({ where: { id: data.id }, data: { name: data.name } })).count ? "saved" : "missing";
      case "renameClass":
        return (await tx.schoolClass.updateMany({ where: { id: data.id }, data: { name: data.name } })).count ? "saved" : "missing";
      case "createAccount": {
        if (await tx.user.findUnique({ where: { email: data.email }, select: { id: true } })) return "exists";
        const userId = randomUUID();
        await tx.user.create({
          data: {
            id: userId, name: data.name, email: data.email, emailVerified: true,
            accounts: { create: { id: randomUUID(), accountId: userId, providerId: "credential", password: digest } },
          },
        });
        return "saved";
      }
      case "editGroup": {
        const { id, name, description, subject, capacity } = data;
        await tx.$queryRaw`SELECT id FROM "LearningGroup" WHERE id = ${id} FOR UPDATE`;
        const group = await tx.learningGroup.findUnique({
          where: { id }, select: { _count: { select: { members: true } } },
        });
        if (!group) return "missing";
        if (capacity < group._count.members) return "capacity";
        await tx.learningGroup.update({ where: { id }, data: { name, description, subject, capacity } });
        return "saved";
      }
      case "deleteGroup":
        return (await tx.learningGroup.deleteMany({ where: { id: data.id } })).count ? "saved" : "missing";
      case "createSchool":
      case "addSchoolAdmin":
      case "removeSchoolAdmin": {
        const email = data.intent === "createSchool" ? data.administratorEmail : data.email;
        const user = await tx.user.findFirst({ where: { email, emailVerified: true }, select: { id: true } });
        if (!user) return "missing";
        if (data.intent === "createSchool") {
          await tx.school.create({ data: { name: data.name, members: { create: { userId: user.id, role: "ADMIN" } } } });
        } else {
          await tx.$queryRaw`SELECT id FROM "School" WHERE id = ${data.id} FOR UPDATE`;
          if (!await tx.school.findUnique({ where: { id: data.id }, select: { id: true } })) return "missing";
          const key = { schoolId: data.id, userId: user.id };
          if (data.intent === "removeSchoolAdmin") {
            if (await tx.schoolMember.count({ where: { schoolId: data.id, role: "ADMIN" } }) <= 1) return "lastSchoolAdmin";
            return (await tx.schoolMember.updateMany({
              where: { ...key, role: "ADMIN" }, data: { role: "MEMBER" },
            })).count ? "saved" : "missing";
          }
          await tx.schoolMember.upsert({
            where: { schoolId_userId: key }, create: { ...key, role: "ADMIN" }, update: { role: "ADMIN" },
          });
        }
        return "saved";
      }
      case "approveSchool":
      case "rejectSchool": {
        const application = await tx.schoolApplication.findUnique({
          where: { id: data.id }, select: { userId: true, name: true },
        });
        if (!application) return "missing";
        await tx.$queryRaw`SELECT id FROM "User" WHERE id = ${application.userId} FOR UPDATE`;
        const approve = data.intent === "approveSchool";
        const changed = await tx.schoolApplication.updateMany({
          where: { id: data.id, status: "PENDING", user: { emailVerified: true } },
          data: { status: approve ? "APPROVED" : "REJECTED", reviewedAt: new Date() },
        });
        if (!changed.count) return "missing";
        if (approve) {
          await tx.school.create({
            data: { name: application.name, members: { create: { userId: application.userId, role: "ADMIN" } } },
          });
        }
        return "saved";
      }
      case "approvePartner":
      case "rejectPartner": {
        const application = await tx.partnerApplication.findUnique({
          where: { id: data.id }, select: { userId: true, organization: true },
        });
        if (!application) return "missing";
        await tx.$queryRaw`SELECT id FROM "User" WHERE id = ${application.userId} FOR UPDATE`;
        const approve = data.intent === "approvePartner";
        if (approve && await tx.providerMember.findFirst({ where: { userId: application.userId }, select: { userId: true } })) {
          return "partnerExists";
        }
        const updated = await tx.partnerApplication.updateMany({
          where: { id: data.id, status: "PENDING", user: { emailVerified: true } },
          data: { status: approve ? "APPROVED" : "REJECTED", reviewedAt: new Date() },
        });
        if (!updated.count) return "missing";
        if (approve) {
          await tx.roomProvider.create({
            data: { name: application.organization, verified: true, members: { create: { userId: application.userId } } },
          });
        }
        return "saved";
      }
      case "createProvider":
        await tx.roomProvider.create({ data: { name: data.name } });
        return "saved";
      case "verifyProvider":
      case "unverifyProvider":
        return (await tx.roomProvider.updateMany({
          where: { id: data.id }, data: { verified: data.intent === "verifyProvider" },
        })).count ? "saved" : "missing";
      case "addPartner":
      case "removePartner": {
        const key = { providerId: data.id, userId: data.userId };
        if (data.intent === "removePartner") {
          await tx.providerMember.deleteMany({ where: key });
        } else {
          const [user, provider] = await Promise.all([
            tx.user.findUnique({ where: { id: data.userId, emailVerified: true }, select: { id: true } }),
            tx.roomProvider.findUnique({ where: { id: data.id }, select: { id: true } }),
          ]);
          if (!user || !provider) return "missing";
          await tx.providerMember.upsert({ where: { providerId_userId: key }, create: key, update: {} });
        }
        return "saved";
      }
      case "activateRoom":
      case "deactivateRoom":
        return (await tx.room.updateMany({
          where: { id: data.id }, data: { active: data.intent === "activateRoom" },
        })).count ? "saved" : "missing";
      case "cancelBooking": {
        const booking = await tx.roomBooking.findUnique({ where: { id: data.id }, select: { userId: true } });
        if (!booking) return "missing";
        try {
          await cancelBookingInTransaction(tx, booking.userId, data.id);
          return "saved";
        } catch (error) {
          if (error instanceof BookingError) return "booking";
          throw error;
        }
      }
    }
  });
  if (outcome === "saved" && (data.intent === "renameRoom" || data.intent === "renameProvider")) {
    revalidatePath("/provider");
    revalidatePath("/dashboard/rooms");
  }
  redirect(`/admin?result=${outcome}`);
}
