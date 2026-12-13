import { z } from "zod";
import { database } from "./db";

export const groupInput = z.object({
  name: z.string().trim().min(3).max(80),
  description: z.string().trim().min(10).max(1000),
  subject: z.string().trim().min(2).max(60),
  capacity: z.coerce.number().int().min(2).max(50),
});

export async function groupMembership(userId: string, groupId: string, join: boolean, schoolId: string | null = null) {
  return database().$transaction(async (tx) => {
    if (schoolId) {
      await tx.$queryRaw`SELECT id FROM "School" WHERE id = ${schoolId} FOR UPDATE`;
      const access = await tx.schoolMember.findUnique({
        where: { schoolId_userId: { schoolId, userId } }, select: { userId: true },
      });
      if (!access) return "missing";
    }
    await tx.$queryRaw`SELECT id FROM "LearningGroup" WHERE id = ${groupId}
      AND "schoolId" IS NOT DISTINCT FROM ${schoolId}::text FOR UPDATE`;
    const group = await tx.learningGroup.findUnique({
      where: { id: groupId, schoolId }, select: { capacity: true, _count: { select: { members: true } } },
    });
    if (!group) return "missing";
    const member = await tx.groupMember.findUnique({ where: { groupId_userId: { groupId, userId } } });
    if (join && !member) {
      if (group._count.members >= group.capacity) return "full";
      await tx.groupMember.create({ data: { groupId, userId } });
    }
    if (!join && member) {
      if (member.owner) return "owner";
      await tx.groupMember.delete({ where: { groupId_userId: { groupId, userId } } });
    }
    return "ok";
  });
}
