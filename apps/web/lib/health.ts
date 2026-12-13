import { database } from "@benconnect/core/db";
export async function checkDatabase() {
  const start = performance.now();
  try {
    await database().$queryRaw`SELECT 1`;
    return { ready: true, latencyMs: Math.round(performance.now() - start) };
  } catch {
    return { ready: false, latencyMs: null };
  }
}
