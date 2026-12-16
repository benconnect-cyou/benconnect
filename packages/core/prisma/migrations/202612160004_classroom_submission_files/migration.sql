ALTER TABLE "ClassroomSubmission" ADD CONSTRAINT "ClassroomSubmission_id_classroomId_key" UNIQUE ("id", "classroomId");

CREATE TABLE "ClassroomSubmissionFile" (
  "id" TEXT NOT NULL PRIMARY KEY,
  "classroomId" TEXT NOT NULL,
  "submissionId" TEXT NOT NULL,
  "filename" TEXT NOT NULL,
  "mimeType" TEXT NOT NULL,
  "size" INTEGER NOT NULL,
  "content" BYTEA NOT NULL,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "ClassroomSubmissionFile_size_check" CHECK ("size" > 0 AND "size" <= 10485760),
  CONSTRAINT "ClassroomSubmissionFile_submissionId_classroomId_fkey" FOREIGN KEY ("submissionId", "classroomId") REFERENCES "ClassroomSubmission"("id", "classroomId") ON DELETE CASCADE
);

CREATE INDEX "ClassroomSubmissionFile_submissionId_createdAt_idx" ON "ClassroomSubmissionFile"("submissionId", "createdAt");
