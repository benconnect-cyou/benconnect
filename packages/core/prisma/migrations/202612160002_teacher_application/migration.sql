CREATE TYPE "TeacherApplicationStatus" AS ENUM ('PENDING', 'APPROVED', 'REJECTED');

CREATE TABLE "TeacherApplication" (
  id text PRIMARY KEY,
  "userId" text NOT NULL REFERENCES "User"(id) ON DELETE CASCADE ON UPDATE CASCADE,
  "schoolId" text NOT NULL REFERENCES "School"(id) ON DELETE RESTRICT ON UPDATE CASCADE,
  statement text NOT NULL,
  status "TeacherApplicationStatus" NOT NULL DEFAULT 'PENDING',
  "submittedAt" timestamp(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "reviewedAt" timestamp(3),
  "reviewerId" text REFERENCES "User"(id) ON DELETE SET NULL ON UPDATE CASCADE,
  CONSTRAINT "TeacherApplication_userId_schoolId_key" UNIQUE ("userId", "schoolId"),
  CONSTRAINT "TeacherApplication_statement_length" CHECK (char_length(statement) BETWEEN 20 AND 1000)
);
CREATE INDEX "TeacherApplication_status_submittedAt_idx" ON "TeacherApplication"(status, "submittedAt");
CREATE INDEX "TeacherApplication_schoolId_status_idx" ON "TeacherApplication"("schoolId", status);
