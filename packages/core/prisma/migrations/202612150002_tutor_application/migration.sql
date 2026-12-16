CREATE TYPE "TutorApplicationStatus" AS ENUM ('AWAITING_GUARDIAN', 'PENDING_REVIEW', 'GUARDIAN_DECLINED', 'APPROVED', 'REJECTED');

CREATE TABLE "TutorApplication" (
  "userId" TEXT PRIMARY KEY REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  "agreementVersion" TEXT NOT NULL,
  "status" "TutorApplicationStatus" NOT NULL,
  "requiresGuardianConsent" BOOLEAN NOT NULL,
  "guardianEmail" TEXT,
  "guardianTokenHash" TEXT,
  "guardianExpiresAt" TIMESTAMP(3),
  "guardianSentAt" TIMESTAMP(3),
  "guardianConsentedAt" TIMESTAMP(3),
  "submittedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "reviewedAt" TIMESTAMP(3),
  CONSTRAINT "TutorApplication_guardian_review_check" CHECK (
    NOT "requiresGuardianConsent" OR "status" NOT IN ('PENDING_REVIEW', 'APPROVED') OR "guardianConsentedAt" IS NOT NULL
  )
);

CREATE UNIQUE INDEX "TutorApplication_guardianTokenHash_key" ON "TutorApplication"("guardianTokenHash");
CREATE INDEX "TutorApplication_status_submittedAt_idx" ON "TutorApplication"("status", "submittedAt");
