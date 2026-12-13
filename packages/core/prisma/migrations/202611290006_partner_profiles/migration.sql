CREATE TABLE "PartnerProfile" (
  "id" text PRIMARY KEY,
  "name" text NOT NULL,
  "description" text NOT NULL,
  "website" text,
  "published" boolean NOT NULL DEFAULT false
);
CREATE INDEX "PartnerProfile_published_name_idx" ON "PartnerProfile"("published", "name");

CREATE TABLE "PartnerLogo" (
  "partnerId" text PRIMARY KEY REFERENCES "PartnerProfile"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  "data" bytea NOT NULL
);
