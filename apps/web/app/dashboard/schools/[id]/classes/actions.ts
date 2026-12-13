"use server";

import { notFound, redirect } from "next/navigation";
import { z } from "zod";
import { database } from "@benconnect/core/db";
import { canPrepareSchoolAccount, prepareSchoolAccount } from "@benconnect/core/school-accounts";
import { requireAccount } from "../../../../../lib/session";

const school = z.object({ schoolId: z.uuid() });
const classroom = school.extend({ classId: z.uuid() });
const name = z.string().trim().min(2).max(80);
const email = z.email().max(254).transform((value) => value.toLowerCase());
const userId = z.string().min(1).max(128);
const command = z.discriminatedUnion("intent", [
  school.extend({ intent: z.literal("createClass"), name }),
  classroom.extend({ intent: z.literal("rename"), name }),
  classroom.extend({ intent: z.literal("addMember"), email }),
  classroom.extend({ intent: z.literal("createAccount"), email, name: name.max(60) }),
  classroom.extend({ intent: z.enum(["removeMember", "transfer"]), userId }),
]);

export async function manageClass(form: FormData) {
  const user = await requireAccount();
  const fields = Object.fromEntries(form);
  const parsed = command.safeParse(fields);
  if (!parsed.success) {
    const scope = school.safeParse(fields);
    redirect(scope.success ? `/dashboard/schools/${scope.data.schoolId}/classes?result=invalid` : "/dashboard/schools");
  }
  const data = parsed.data;
  const { schoolId } = data;
  const result = await database().$transaction(async (tx) => {
    await tx.$queryRaw`SELECT id FROM "School" WHERE id = ${schoolId} FOR UPDATE`;
    const actor = await tx.schoolMember.findFirst({
      where: { schoolId, userId: user.id, role: { in: ["ADMIN", "TEACHER"] } }, select: { role: true },
    });
    if (!actor) notFound();

    if (data.intent === "createClass") {
      await tx.schoolClass.create({ data: { schoolId, teacherId: user.id, name: data.name } });
      return "saved";
    }

    const target = await tx.schoolClass.findFirst({
      where: { id: data.classId, schoolId, ...(actor.role === "TEACHER" ? { teacherId: user.id } : {}) },
      select: { id: true },
    });
    if (!target) notFound();
    const key = { schoolId, classId: target.id };

    switch (data.intent) {
      case "rename":
        await tx.schoolClass.update({ where: { id: target.id }, data: { name: data.name } });
        return "saved";
      case "addMember": {
        const member = await tx.schoolMember.findFirst({
          where: { schoolId, role: "MEMBER", user: { email: data.email } }, select: { userId: true },
        });
        if (!member) return "memberMissing";
        await tx.schoolClassMember.createMany({ data: [{ ...key, userId: member.userId }], skipDuplicates: true });
        return "saved";
      }
      case "createAccount": {
        if (!canPrepareSchoolAccount()) return "registrationClosed";
        const id = await prepareSchoolAccount(tx, schoolId, { name: data.name, email: data.email });
        if (!id) return "accountExists";
        await tx.schoolClassMember.create({ data: { ...key, userId: id } });
        return "accountCreated";
      }
      case "removeMember":
        return (await tx.schoolClassMember.deleteMany({ where: { ...key, userId: data.userId } })).count ? "saved" : "memberMissing";
      case "transfer": {
        if (actor.role !== "ADMIN") notFound();
        const teacher = await tx.schoolMember.findFirst({
          where: { schoolId, userId: data.userId, role: { in: ["ADMIN", "TEACHER"] }, user: { emailVerified: true } },
          select: { userId: true },
        });
        if (!teacher) return "teacherMissing";
        await tx.schoolClass.update({ where: { id: target.id }, data: { teacherId: teacher.userId } });
        return "saved";
      }
    }
  });

  const hash = data.intent === "createClass" ? "" : `#class-${data.classId}`;
  redirect(`/dashboard/schools/${schoolId}/classes?result=${result}${hash}`);
}
