CREATE TYPE "ClassroomStatus" AS ENUM ('ACTIVE', 'ARCHIVED', 'DISABLED');
CREATE TYPE "ClassroomRole" AS ENUM ('OWNER', 'ADMIN', 'TEACHER', 'STUDENT', 'PARENT');

CREATE TABLE "Classroom" (
  id text PRIMARY KEY,
  slug text NOT NULL UNIQUE,
  name text NOT NULL,
  description text NOT NULL DEFAULT '',
  "welcomeText" text NOT NULL DEFAULT '',
  "schoolYear" text NOT NULL DEFAULT '',
  grade text NOT NULL DEFAULT '',
  "accentColor" text NOT NULL DEFAULT '#2563eb',
  status "ClassroomStatus" NOT NULL DEFAULT 'ACTIVE',
  "schoolId" text NOT NULL REFERENCES "School"(id) ON DELETE RESTRICT ON UPDATE CASCADE,
  "ownerId" text NOT NULL REFERENCES "User"(id) ON DELETE RESTRICT ON UPDATE CASCADE,
  "createdAt" timestamp(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" timestamp(3) NOT NULL,
  CONSTRAINT "Classroom_slug_format" CHECK (slug ~ '^[a-z0-9]([a-z0-9-]{1,61}[a-z0-9])$'),
  CONSTRAINT "Classroom_slug_reserved" CHECK (slug NOT IN
    ('admin','api','dashboard','login','auth','www','support','mail','status','system','root','assets','static','cdn'))
);
CREATE INDEX "Classroom_schoolId_createdAt_idx" ON "Classroom"("schoolId", "createdAt");
CREATE INDEX "Classroom_ownerId_idx" ON "Classroom"("ownerId");

CREATE TABLE "ClassroomMember" (
  "classroomId" text NOT NULL REFERENCES "Classroom"(id) ON DELETE CASCADE ON UPDATE CASCADE,
  "userId" text NOT NULL REFERENCES "User"(id) ON DELETE CASCADE ON UPDATE CASCADE,
  role "ClassroomRole" NOT NULL,
  "createdAt" timestamp(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY ("classroomId", "userId")
);
CREATE INDEX "ClassroomMember_userId_role_idx" ON "ClassroomMember"("userId", role);

CREATE TABLE "ClassroomSlugHistory" (
  slug text PRIMARY KEY,
  "classroomId" text NOT NULL REFERENCES "Classroom"(id) ON DELETE RESTRICT ON UPDATE CASCADE,
  "createdAt" timestamp(3) NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE INDEX "ClassroomSlugHistory_classroomId_idx" ON "ClassroomSlugHistory"("classroomId");

CREATE TABLE "ClassroomAnnouncement" (
  id text PRIMARY KEY,
  "classroomId" text NOT NULL REFERENCES "Classroom"(id) ON DELETE CASCADE ON UPDATE CASCADE,
  title text NOT NULL,
  body text NOT NULL,
  visibility text NOT NULL DEFAULT 'PUBLIC' CHECK (visibility IN ('PUBLIC', 'MEMBERS', 'TEACHERS')),
  "publishedAt" timestamp(3),
  "createdAt" timestamp(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" timestamp(3) NOT NULL
);
CREATE INDEX "ClassroomAnnouncement_classroomId_visibility_publishedAt_idx"
  ON "ClassroomAnnouncement"("classroomId", visibility, "publishedAt");

CREATE TABLE "ClassroomAssignment" (
  id text PRIMARY KEY,
  "classroomId" text NOT NULL REFERENCES "Classroom"(id) ON DELETE CASCADE ON UPDATE CASCADE,
  title text NOT NULL,
  body text NOT NULL,
  subject text NOT NULL,
  "dueAt" timestamp(3),
  "allowLate" boolean NOT NULL DEFAULT false,
  visibility text NOT NULL DEFAULT 'PUBLIC' CHECK (visibility IN ('PUBLIC', 'MEMBERS', 'TEACHERS')),
  "publishedAt" timestamp(3),
  "createdAt" timestamp(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" timestamp(3) NOT NULL,
  CONSTRAINT "ClassroomAssignment_id_classroomId_key" UNIQUE (id, "classroomId")
);
CREATE INDEX "ClassroomAssignment_classroomId_visibility_publishedAt_idx"
  ON "ClassroomAssignment"("classroomId", visibility, "publishedAt");

CREATE TABLE "ClassroomSubmission" (
  id text PRIMARY KEY,
  "classroomId" text NOT NULL REFERENCES "Classroom"(id) ON DELETE CASCADE ON UPDATE CASCADE,
  "assignmentId" text NOT NULL,
  "userId" text NOT NULL REFERENCES "User"(id) ON DELETE CASCADE ON UPDATE CASCADE,
  text text NOT NULL,
  status text NOT NULL DEFAULT 'SUBMITTED' CHECK (status IN ('SUBMITTED', 'LATE', 'REVIEWED', 'REVISION')),
  "submittedAt" timestamp(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" timestamp(3) NOT NULL,
  feedback text,
  "feedbackAt" timestamp(3),
  CONSTRAINT "ClassroomSubmission_assignmentId_userId_key" UNIQUE ("assignmentId", "userId"),
  CONSTRAINT "ClassroomSubmission_assignmentId_classroomId_fkey" FOREIGN KEY ("assignmentId", "classroomId")
    REFERENCES "ClassroomAssignment"(id, "classroomId") ON DELETE CASCADE ON UPDATE CASCADE
);
CREATE INDEX "ClassroomSubmission_classroomId_userId_idx" ON "ClassroomSubmission"("classroomId", "userId");

CREATE TABLE "ClassroomAuthCode" (
  digest text PRIMARY KEY,
  slug text NOT NULL,
  "userId" text NOT NULL REFERENCES "User"(id) ON DELETE CASCADE ON UPDATE CASCADE,
  state text NOT NULL,
  "expiresAt" timestamp(3) NOT NULL,
  "createdAt" timestamp(3) NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE INDEX "ClassroomAuthCode_expiresAt_idx" ON "ClassroomAuthCode"("expiresAt");
