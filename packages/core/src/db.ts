import { PrismaPg } from "@prisma/adapter-pg";
import { PrismaClient } from "../generated/client";

const globalDb = globalThis as typeof globalThis & { benconnectDb?: PrismaClient };

export function database() {
  const connectionString = process.env.DATABASE_URL;
  if (!connectionString) throw new Error("DATABASE_URL fehlt");
  return globalDb.benconnectDb ??= new PrismaClient({ adapter: new PrismaPg({ connectionString, connectionTimeoutMillis: 5000, statement_timeout: 8000 }) });
}
