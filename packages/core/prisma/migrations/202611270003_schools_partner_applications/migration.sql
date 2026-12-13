CREATE TYPE "SchoolRole" AS ENUM ('ADMIN', 'MEMBER');
CREATE TYPE "PartnerApplicationStatus" AS ENUM ('PENDING', 'APPROVED', 'REJECTED');

CREATE TABLE "School" (
  "id" text PRIMARY KEY,
  "name" text NOT NULL
);

CREATE TABLE "SchoolMember" (
  "schoolId" text NOT NULL REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  "userId" text NOT NULL REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  "role" "SchoolRole" NOT NULL DEFAULT 'MEMBER',
  PRIMARY KEY ("schoolId", "userId")
);
CREATE INDEX "SchoolMember_userId_idx" ON "SchoolMember"("userId");

ALTER TABLE "LearningGroup" ADD COLUMN "schoolId" text
  REFERENCES "School"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
CREATE INDEX "LearningGroup_schoolId_createdAt_id_idx" ON "LearningGroup"("schoolId", "createdAt", "id");

CREATE TABLE "PartnerApplication" (
  "id" text PRIMARY KEY,
  "userId" text NOT NULL UNIQUE REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  "organization" text NOT NULL,
  "description" text NOT NULL,
  "status" "PartnerApplicationStatus" NOT NULL DEFAULT 'PENDING',
  "submittedAt" timestamp(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "reviewedAt" timestamp(3)
);
CREATE INDEX "PartnerApplication_status_submittedAt_idx" ON "PartnerApplication"("status", "submittedAt");
