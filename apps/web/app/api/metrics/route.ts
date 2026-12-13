import { checkDatabase } from "../../../lib/health";

export const dynamic = "force-dynamic";

export async function GET() {
  const result = await checkDatabase();
  const lines = [
    "# HELP benconnect_database_ready PostgreSQL connection and query succeeded",
    "# TYPE benconnect_database_ready gauge",
    `benconnect_database_ready ${result.ready ? 1 : 0}`,
  ];
  if (result.latencyMs !== null) {
    lines.push("# TYPE benconnect_database_probe_duration_seconds gauge",
      `benconnect_database_probe_duration_seconds ${result.latencyMs / 1000}`);
  }
  return new Response(lines.join("\n") + "\n", {
    headers: { "Content-Type": "text/plain; version=0.0.4; charset=utf-8", "Cache-Control": "no-store" },
  });
}
