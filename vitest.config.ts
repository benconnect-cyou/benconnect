import { defineConfig } from "vitest/config";
export default defineConfig({
  test: { include: ["tests/*.test.ts"], exclude: process.env.RUN_DATABASE_TESTS === "true" ? [] : ["**/*.integration.test.ts"] },
});
