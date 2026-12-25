ALTER TABLE "TutorApplication"
  ADD COLUMN "responsibilityName" TEXT,
  ADD COLUMN "responsibilityVersion" TEXT,
  ADD COLUMN "responsibilityAcceptedAt" TIMESTAMP(3);

ALTER TABLE "TutorApplication"
  ADD CONSTRAINT "TutorApplication_responsibility_complete_check" CHECK (
    ("responsibilityName" IS NULL AND "responsibilityVersion" IS NULL AND "responsibilityAcceptedAt" IS NULL)
    OR
    ("responsibilityName" IS NOT NULL AND "responsibilityVersion" IS NOT NULL AND "responsibilityAcceptedAt" IS NOT NULL)
  );
