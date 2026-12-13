import { randomUUID } from "node:crypto";
import { expect, it } from "vitest";
import { database } from "../packages/core/src/db";
import { groupMembership } from "../packages/core/src/groups";

it("allows school group membership only through the member's school", async () => {
  const db = database();
  const [member, outsider, school, otherSchool, privateGroup, publicGroup] = Array.from({ length: 6 }, () => randomUUID());
  try {
    await db.user.createMany({
      data: [member, outsider].map((id) => ({ id, email: `${id}@example.test`, name: "Sandbox" })),
    });
    await db.school.createMany({ data: [{ id: school, name: "Sandbox A" }, { id: otherSchool, name: "Sandbox B" }] });
    await db.schoolMember.createMany({
      data: [{ schoolId: school, userId: member }, { schoolId: otherSchool, userId: outsider }],
    });
    const fields = { name: "Sandbox", subject: "Mathematik", description: "Synthetische Lerngruppe", capacity: 2 };
    await db.learningGroup.createMany({
      data: [{ ...fields, id: privateGroup, schoolId: school }, { ...fields, id: publicGroup }],
    });

    await expect(groupMembership(member, privateGroup, true)).resolves.toBe("missing");
    await expect(groupMembership(outsider, privateGroup, true, school)).resolves.toBe("missing");
    await expect(groupMembership(outsider, privateGroup, true, otherSchool)).resolves.toBe("missing");
    await expect(groupMembership(member, publicGroup, true, school)).resolves.toBe("missing");
    await expect(groupMembership(member, privateGroup, true, school)).resolves.toBe("ok");
    await expect(groupMembership(outsider, publicGroup, true)).resolves.toBe("ok");
  } finally {
    await db.learningGroup.deleteMany({ where: { id: { in: [privateGroup, publicGroup] } } });
    await db.school.deleteMany({ where: { id: { in: [school, otherSchool] } } });
    await db.user.deleteMany({ where: { id: { in: [member, outsider] } } });
    await db.$disconnect();
  }
});

it("rejects class assignments across school boundaries", async () => {
  const db = database();
  const [teacher, outsider, school, otherSchool, classroom] = Array.from({ length: 5 }, () => randomUUID());
  try {
    await db.user.createMany({
      data: [teacher, outsider].map((id) => ({ id, email: `${id}@example.test`, name: "Sandbox" })),
    });
    await db.school.createMany({ data: [{ id: school, name: "Sandbox A" }, { id: otherSchool, name: "Sandbox B" }] });
    await db.schoolMember.createMany({
      data: [
        { schoolId: school, userId: teacher, role: "TEACHER" },
        { schoolId: otherSchool, userId: outsider },
      ],
    });
    await db.schoolClass.create({ data: { id: classroom, schoolId: school, teacherId: teacher, name: "Sandbox" } });

    await expect(db.schoolClassMember.create({
      data: { schoolId: school, classId: classroom, userId: outsider },
    })).rejects.toMatchObject({ code: "P2003" });
    await expect(db.schoolClassMember.create({
      data: { schoolId: otherSchool, classId: classroom, userId: outsider },
    })).rejects.toMatchObject({ code: "P2003" });
  } finally {
    await db.schoolClass.deleteMany({ where: { id: classroom } });
    await db.school.deleteMany({ where: { id: { in: [school, otherSchool] } } });
    await db.user.deleteMany({ where: { id: { in: [teacher, outsider] } } });
    await db.$disconnect();
  }
});
