import { randomBytes, randomUUID } from "node:crypto";
import { open, unlink } from "node:fs/promises";
import { createRequire } from "node:module";

const [credentialPath] = process.argv.slice(2);
if (!credentialPath || !process.env.DATABASE_URL) {
  throw new Error("DATABASE_URL und ein Pfad für die Zugangsdaten sind erforderlich.");
}

const requireCore = createRequire(new URL("../packages/core/package.json", import.meta.url));
const requireAdapter = createRequire(requireCore.resolve("@prisma/adapter-pg"));
const { Client } = requireAdapter("pg");
const { hash } = requireCore("@node-rs/argon2");
const email = "admin@benconnect.example";
const password = randomBytes(32).toString("base64url");
const digest = await hash(password, { memoryCost: 19456, timeCost: 2, parallelism: 1 });
const client = new Client({ connectionString: process.env.DATABASE_URL });
const credentials = await open(credentialPath, "wx", 0o600);
let committed = false;
try {
  await credentials.writeFile(`https://benconnect.cyou/login\nE-Mail: ${email}\nPasswort: ${password}\n`);
  await credentials.sync();
  await client.connect();
  await client.query("BEGIN");
  const id = randomUUID();
  await client.query(
    'INSERT INTO "User" ("id", "name", "email", "emailVerified", "isAdmin", "updatedAt") VALUES ($1, $2, $3, true, true, NOW())',
    [id, "BenConnect Admin", email],
  );
  await client.query(
    'INSERT INTO "Account" ("id", "accountId", "providerId", "userId", "password", "updatedAt") VALUES ($1, $2, $3, $2, $4, NOW())',
    [randomUUID(), id, "credential", digest],
  );
  await client.query("COMMIT");
  committed = true;
} finally {
  await credentials.close();
  await client.end();
  if (!committed) await unlink(credentialPath);
}
