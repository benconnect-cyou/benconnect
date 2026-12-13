ALTER TYPE "SchoolRole" ADD VALUE 'TEACHER';

CREATE TABLE "SchoolClass" (
  "id" text PRIMARY KEY,
  "schoolId" text NOT NULL REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  "teacherId" text NOT NULL,
  "name" text NOT NULL,
  CONSTRAINT "SchoolClass_schoolId_id_key" UNIQUE ("schoolId", "id"),
  CONSTRAINT "SchoolClass_schoolId_teacherId_fkey" FOREIGN KEY ("schoolId", "teacherId")
    REFERENCES "SchoolMember"("schoolId", "userId") ON DELETE RESTRICT ON UPDATE CASCADE
);
CREATE INDEX "SchoolClass_schoolId_teacherId_idx" ON "SchoolClass"("schoolId", "teacherId");

CREATE TABLE "SchoolClassMember" (
  "schoolId" text NOT NULL,
  "classId" text NOT NULL,
  "userId" text NOT NULL,
  PRIMARY KEY ("schoolId", "classId", "userId"),
  CONSTRAINT "SchoolClassMember_schoolId_classId_fkey" FOREIGN KEY ("schoolId", "classId")
    REFERENCES "SchoolClass"("schoolId", "id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "SchoolClassMember_schoolId_userId_fkey" FOREIGN KEY ("schoolId", "userId")
    REFERENCES "SchoolMember"("schoolId", "userId") ON DELETE CASCADE ON UPDATE CASCADE
);
CREATE INDEX "SchoolClassMember_schoolId_userId_idx" ON "SchoolClassMember"("schoolId", "userId");
