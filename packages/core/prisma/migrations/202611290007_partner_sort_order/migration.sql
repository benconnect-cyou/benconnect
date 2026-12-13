ALTER TABLE "PartnerProfile" ADD COLUMN "sortOrder" integer NOT NULL DEFAULT 1000;
DROP INDEX "PartnerProfile_published_name_idx";
CREATE INDEX "PartnerProfile_published_sortOrder_name_idx" ON "PartnerProfile"("published", "sortOrder", "name");
