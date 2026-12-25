-- Einladungen in öffentliche Lerngruppen: personenbezogene Einladungen und Einmal-Links.
CREATE TABLE "GroupInvitation" (
    "id" TEXT NOT NULL,
    "groupId" TEXT NOT NULL,
    "inviteeId" TEXT NOT NULL,
    "inviterId" TEXT NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "GroupInvitation_pkey" PRIMARY KEY ("id"),
    CONSTRAINT "GroupInvitation_groupId_fkey" FOREIGN KEY ("groupId") REFERENCES "LearningGroup"("id") ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT "GroupInvitation_inviteeId_fkey" FOREIGN KEY ("inviteeId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT "GroupInvitation_inviterId_fkey" FOREIGN KEY ("inviterId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE UNIQUE INDEX "GroupInvitation_groupId_inviteeId_key" ON "GroupInvitation"("groupId", "inviteeId");
CREATE INDEX "GroupInvitation_inviteeId_createdAt_id_idx" ON "GroupInvitation"("inviteeId", "createdAt", "id");
CREATE INDEX "GroupInvitation_inviterId_idx" ON "GroupInvitation"("inviterId");

CREATE TABLE "GroupInviteLink" (
    "id" TEXT NOT NULL,
    "groupId" TEXT NOT NULL,
    "creatorId" TEXT NOT NULL,
    "digest" TEXT NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "usedAt" TIMESTAMP(3),
    "usedById" TEXT,
    "revokedAt" TIMESTAMP(3),
    CONSTRAINT "GroupInviteLink_pkey" PRIMARY KEY ("id"),
    CONSTRAINT "GroupInviteLink_digest_check" CHECK (char_length("digest") = 64),
    CONSTRAINT "GroupInviteLink_groupId_fkey" FOREIGN KEY ("groupId") REFERENCES "LearningGroup"("id") ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT "GroupInviteLink_creatorId_fkey" FOREIGN KEY ("creatorId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT "GroupInviteLink_usedById_fkey" FOREIGN KEY ("usedById") REFERENCES "User"("id") ON DELETE SET NULL ON UPDATE CASCADE
);

CREATE UNIQUE INDEX "GroupInviteLink_digest_key" ON "GroupInviteLink"("digest");
CREATE INDEX "GroupInviteLink_groupId_createdAt_id_idx" ON "GroupInviteLink"("groupId", "createdAt", "id");
CREATE INDEX "GroupInviteLink_creatorId_idx" ON "GroupInviteLink"("creatorId");
CREATE INDEX "GroupInviteLink_usedById_idx" ON "GroupInviteLink"("usedById");
