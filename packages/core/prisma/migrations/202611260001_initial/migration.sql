CREATE EXTENSION IF NOT EXISTS btree_gist;
CREATE TYPE "BookingStatus" AS ENUM ('DRAFT','APPROVAL_REQUIRED','REQUESTED','HELD','CONFIRMED','REJECTED','CANCELLED','COMPLETED','EXPIRED','FAILED');

CREATE TABLE "User" (
  "id" text PRIMARY KEY, "name" text NOT NULL, "email" text NOT NULL UNIQUE,
  "emailVerified" boolean NOT NULL DEFAULT false, "image" text,
  "createdAt" timestamp(3) NOT NULL DEFAULT CURRENT_TIMESTAMP, "updatedAt" timestamp(3) NOT NULL
);
CREATE TABLE "Session" (
  "id" text PRIMARY KEY, "token" text NOT NULL UNIQUE, "expiresAt" timestamp(3) NOT NULL,
  "createdAt" timestamp(3) NOT NULL DEFAULT CURRENT_TIMESTAMP, "updatedAt" timestamp(3) NOT NULL,
  "ipAddress" text, "userAgent" text, "userId" text NOT NULL REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE
);
CREATE INDEX "Session_userId_idx" ON "Session"("userId");
CREATE TABLE "Account" (
  "id" text PRIMARY KEY, "accountId" text NOT NULL, "providerId" text NOT NULL,
  "userId" text NOT NULL REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  "accessToken" text, "refreshToken" text, "idToken" text, "accessTokenExpiresAt" timestamp(3),
  "refreshTokenExpiresAt" timestamp(3), "scope" text, "password" text,
  "createdAt" timestamp(3) NOT NULL DEFAULT CURRENT_TIMESTAMP, "updatedAt" timestamp(3) NOT NULL
);
CREATE UNIQUE INDEX "Account_providerId_accountId_key" ON "Account"("providerId","accountId");
CREATE INDEX "Account_userId_idx" ON "Account"("userId");
CREATE TABLE "Verification" (
  "id" text PRIMARY KEY, "identifier" text NOT NULL, "value" text NOT NULL, "expiresAt" timestamp(3) NOT NULL,
  "createdAt" timestamp(3) NOT NULL DEFAULT CURRENT_TIMESTAMP, "updatedAt" timestamp(3) NOT NULL
);
CREATE INDEX "Verification_identifier_idx" ON "Verification"("identifier");
CREATE TABLE "LearningGroup" (
  "id" text PRIMARY KEY, "name" text NOT NULL, "description" text NOT NULL, "subject" text NOT NULL,
  "capacity" integer NOT NULL CHECK ("capacity" BETWEEN 2 AND 50),
  "createdAt" timestamp(3) NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE INDEX "LearningGroup_createdAt_id_idx" ON "LearningGroup"("createdAt","id");
CREATE TABLE "GroupMember" (
  "groupId" text NOT NULL REFERENCES "LearningGroup"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  "userId" text NOT NULL REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  "owner" boolean NOT NULL DEFAULT false, PRIMARY KEY ("groupId","userId")
);
CREATE INDEX "GroupMember_userId_idx" ON "GroupMember"("userId");
CREATE TABLE "RoomProvider" ("id" text PRIMARY KEY, "name" text NOT NULL, "verified" boolean NOT NULL DEFAULT false);
CREATE TABLE "ProviderMember" (
  "providerId" text NOT NULL REFERENCES "RoomProvider"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  "userId" text NOT NULL REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  PRIMARY KEY ("providerId","userId")
);
CREATE INDEX "ProviderMember_userId_idx" ON "ProviderMember"("userId");
CREATE TABLE "Room" (
  "id" text PRIMARY KEY, "providerId" text NOT NULL REFERENCES "RoomProvider"("id") ON UPDATE CASCADE,
  "name" text NOT NULL, "location" text NOT NULL, "capacity" integer NOT NULL CHECK ("capacity" > 0),
  "access" text NOT NULL, "active" boolean NOT NULL DEFAULT false
);
CREATE INDEX "Room_providerId_idx" ON "Room"("providerId");
CREATE TABLE "RoomBooking" (
  "id" text PRIMARY KEY, "number" text NOT NULL UNIQUE,
  "userId" text NOT NULL REFERENCES "User"("id") ON UPDATE CASCADE,
  "roomId" text NOT NULL REFERENCES "Room"("id") ON UPDATE CASCADE,
  "requestKey" text NOT NULL, "start" timestamptz(3) NOT NULL, "end" timestamptz(3) NOT NULL,
  "attendees" integer NOT NULL CHECK ("attendees" > 0), "status" "BookingStatus" NOT NULL DEFAULT 'CONFIRMED',
  "createdAt" timestamp(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "roomName" text NOT NULL, "providerName" text NOT NULL, "location" text NOT NULL, "access" text NOT NULL,
  CHECK ("end" > "start" AND "end" <= "start" + interval '2 hours'),
  CONSTRAINT "RoomBooking_no_overlap" EXCLUDE USING gist (
    "roomId" WITH =, tstzrange("start", "end", '[)') WITH &&
  ) WHERE ("status" IN ('CONFIRMED','HELD'))
);
CREATE UNIQUE INDEX "RoomBooking_userId_requestKey_key" ON "RoomBooking"("userId","requestKey");
CREATE INDEX "RoomBooking_roomId_start_idx" ON "RoomBooking"("roomId","start");
CREATE TABLE "CalendarEvent" (
  "id" text PRIMARY KEY, "bookingId" text NOT NULL UNIQUE REFERENCES "RoomBooking"("id") ON DELETE CASCADE ON UPDATE CASCADE
);
CREATE TABLE "BookingMail" (
  "bookingId" text PRIMARY KEY REFERENCES "RoomBooking"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  "dueAt" timestamp(3) NOT NULL DEFAULT CURRENT_TIMESTAMP, "sentAt" timestamp(3), "attempts" integer NOT NULL DEFAULT 0,
  "leaseToken" text
);
CREATE INDEX "BookingMail_sentAt_dueAt_idx" ON "BookingMail"("sentAt","dueAt");
CREATE TABLE "RoomAvailability" (
  "id" text PRIMARY KEY,
  "roomId" text NOT NULL REFERENCES "Room"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  "start" timestamptz(3) NOT NULL, "end" timestamptz(3) NOT NULL,
  CHECK ("end" > "start")
);
CREATE INDEX "RoomAvailability_roomId_start_idx" ON "RoomAvailability"("roomId","start");
