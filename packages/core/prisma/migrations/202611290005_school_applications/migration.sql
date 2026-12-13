CREATE TYPE "SchoolApplicationStatus" AS ENUM ('PENDING', 'APPROVED', 'REJECTED');

CREATE TABLE "SchoolApplication" (
  "id" text PRIMARY KEY,
  "userId" text NOT NULL UNIQUE REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  "name" text NOT NULL,
  "location" text NOT NULL,
  "description" text NOT NULL,
  "status" "SchoolApplicationStatus" NOT NULL DEFAULT 'PENDING',
  "submittedAt" timestamp(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "reviewedAt" timestamp(3)
);
CREATE INDEX "SchoolApplication_status_submittedAt_idx" ON "SchoolApplication"("status", "submittedAt");
