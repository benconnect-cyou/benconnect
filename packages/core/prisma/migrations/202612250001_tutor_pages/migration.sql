CREATE TABLE "TutorPage" (
    "userId" TEXT PRIMARY KEY REFERENCES "TutorWallet"("userId") ON DELETE CASCADE ON UPDATE CASCADE,
    "slug" TEXT NOT NULL UNIQUE CHECK ("slug" ~ '^[a-z0-9](?:[a-z0-9-]*[a-z0-9])$' AND char_length("slug") BETWEEN 2 AND 63),
    "html" TEXT NOT NULL CHECK (char_length("html") BETWEEN 1 AND 200000),
    "publishedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL
);
