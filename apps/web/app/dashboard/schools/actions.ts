"use server";

import { notFound, redirect } from "next/navigation";
import { z } from "zod";
import { database } from "@benconnect/core/db";
import { canPrepareSchoolAccount, prepareSchoolAccount } from "@benconnect/core/school-accounts";
import { groupInput, groupMembership } from "@benconnect/core/groups";
import { requireAccount } from "../../../lib/session";

const scope = z.object({ schoolId: z.uuid() });
const email = z.email().max(254).transform((value) => value.toLowerCase());
const edit = z.discriminatedUnion("intent", [
  scope.extend({ intent: z.literal("rename"), name: z.string().trim().min(2).max(120) }),
  scope.extend({ intent: z.literal("addMember"), email }),
  scope.extend({ intent: z.literal("createMemberAccount"), email, name: z.string().trim().min(2).max(60) }),
  scope.extend({ intent: z.enum(["grantTeacher", "revokeTeacher"]), userId: z.string().min(1).max(128) }),
  scope.extend({ intent: z.literal("removeMember"), userId: z.string().min(1).max(128) }),
  groupInput.extend(scope.shape).extend({ intent: z.literal("createGroup") }),
  groupInput.extend(scope.shape).extend({ intent: z.literal("editGroup"), groupId: z.uuid() }),
  scope.extend({ intent: z.literal("deleteGroup"), groupId: z.uuid() }),
]);
const membershipInput = scope.extend({ groupId: z.uuid(), intent: z.enum(["join", "leave"]) });

export async function manageSchool(form: FormData) {
  const user = await requireAccount();
  const parsed = edit.safeParse(Object.fromEntries(form));
  if (!parsed.success) {
    const school = scope.safeParse(Object.fromEntries(form));
    redirect(school.success ? `/dashboard/schools/${school.data.schoolId}?result=invalid` : "/dashboard/schools");
  }
  const data = parsed.data;
  const { schoolId } = data;
  const result = await database().$transaction(async (tx) => {
    await tx.$queryRaw`SELECT id FROM "School" WHERE id = ${schoolId} FOR UPDATE`;
    const admin = await tx.schoolMember.findFirst({ where: { schoolId, userId: user.id, role: "ADMIN" }, select: { userId: true } });
    if (!admin) notFound();

    switch (data.intent) {
      case "rename":
        await tx.school.update({ where: { id: schoolId }, data: { name: data.name } });
        return "saved";
      case "addMember": {
        const member = await tx.user.findFirst({ where: { email: data.email, emailVerified: true }, select: { id: true } });
        if (!member) return "account";
        const key = { schoolId, userId: member.id };
        await tx.schoolMember.upsert({ where: { schoolId_userId: key }, create: key, update: {} });
        return "saved";
      }
      case "createMemberAccount": {
        if (!canPrepareSchoolAccount()) return "registrationClosed";
        const account = await prepareSchoolAccount(tx, schoolId, { name: data.name, email: data.email });
        return account ? "accountCreated" : "accountExists";
      }
      case "grantTeacher":
      case "revokeTeacher": {
        const grant = data.intent === "grantTeacher";
        if (!grant && await tx.schoolClass.count({ where: { schoolId, teacherId: data.userId } })) return "teacherHasClasses";
        const changed = await tx.schoolMember.updateMany({
          where: {
            schoolId, userId: data.userId, role: grant ? "MEMBER" : "TEACHER",
            user: { emailVerified: true },
          },
          data: { role: grant ? "TEACHER" : "MEMBER" },
        });
        return changed.count ? "saved" : "missing";
      }
      case "removeMember": {
        const removed = await tx.schoolMember.deleteMany({ where: { schoolId, userId: data.userId, role: "MEMBER" } });
        if (!removed.count) return "missing";
        await tx.groupMember.deleteMany({ where: { userId: data.userId, group: { schoolId } } });
        return "saved";
      }
      case "createGroup":
      case "editGroup": {
        const { name, description, subject, capacity } = data;
        const fields = { name, description, subject, capacity };
        if (data.intent === "createGroup") {
          await tx.learningGroup.create({ data: { ...fields, schoolId } });
        } else {
          await tx.$queryRaw`SELECT id FROM "LearningGroup" WHERE id = ${data.groupId} AND "schoolId" = ${schoolId} FOR UPDATE`;
          const group = await tx.learningGroup.findFirst({
            where: { id: data.groupId, schoolId }, select: { _count: { select: { members: true } } },
          });
          if (!group) return "missing";
          if (capacity < group._count.members) return "capacity";
          await tx.learningGroup.update({ where: { id: data.groupId }, data: fields });
        }
        return "saved";
      }
      case "deleteGroup":
        return (await tx.learningGroup.deleteMany({ where: { id: data.groupId, schoolId } })).count ? "saved" : "missing";
    }
  });
  redirect(`/dashboard/schools/${schoolId}?result=${result}`);
}

export async function changeSchoolGroupMembership(form: FormData) {
  const user = await requireAccount();
  const parsed = membershipInput.safeParse(Object.fromEntries(form));
  if (!parsed.success) redirect("/dashboard/schools");
  const { schoolId, groupId, intent } = parsed.data;
  const result = await groupMembership(user.id, groupId, intent === "join", schoolId);
  redirect(`/dashboard/schools/${schoolId}?result=${result === "ok" ? "saved" : result}`);
}
