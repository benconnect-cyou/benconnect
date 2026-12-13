CREATE TYPE "WebsiteGenerationStatus" AS ENUM ('RUNNING', 'SUCCEEDED', 'FAILED');

CREATE TABLE "TutorWallet" (
    "userId" TEXT PRIMARY KEY REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE,
    "points" INTEGER NOT NULL DEFAULT 10 CHECK ("points" >= 0)
);

CREATE TABLE "WebsiteGeneration" (
    "userId" TEXT NOT NULL REFERENCES "TutorWallet"("userId") ON DELETE CASCADE ON UPDATE CASCADE,
    "requestKey" UUID NOT NULL,
    "promptHash" TEXT NOT NULL,
    "status" "WebsiteGenerationStatus" NOT NULL DEFAULT 'RUNNING',
    "expiresAt" TIMESTAMP(3) NOT NULL,
    "html" TEXT,
    PRIMARY KEY ("userId", "requestKey")
);

CREATE INDEX "WebsiteGeneration_userId_status_expiresAt_idx"
    ON "WebsiteGeneration"("userId", "status", "expiresAt");
