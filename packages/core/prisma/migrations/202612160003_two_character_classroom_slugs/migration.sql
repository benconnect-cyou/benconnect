ALTER TABLE "Classroom" DROP CONSTRAINT "Classroom_slug_format";
ALTER TABLE "Classroom" ADD CONSTRAINT "Classroom_slug_format"
  CHECK (slug ~ '^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])$');
