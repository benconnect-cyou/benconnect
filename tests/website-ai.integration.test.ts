import { randomUUID } from "node:crypto";
import { afterAll, afterEach, beforeAll, expect, it, vi } from "vitest";
import { database } from "../packages/core/src/db";
import { registerTutor, generateWebsite, tutorBalance } from "../packages/core/src/website-ai";

import { GET, POST } from "../apps/web/app/api/v1/[[...path]]/route";
import { account } from "../apps/web/lib/session";

vi.mock("../apps/web/lib/session", () => ({ account: vi.fn() }));

afterEach(() => {
  vi.unstubAllEnvs();
  vi.unstubAllGlobals();
  vi.resetAllMocks();
});

const [tutor, otherTutor, unverified, routeTutor, refundTutor] = Array.from({ length: 5 }, () => randomUUID());
const users = [tutor, otherTutor, unverified, routeTutor, refundTutor];

beforeAll(async () => {
  await database().user.createMany({
    data: users.map((id) => ({
      id, email: `${id}@example.test`, name: "Test", emailVerified: id !== unverified,
    })),
  });
});

afterAll(async () => {
  await database().user.deleteMany({ where: { id: { in: users } } });
  await database().$disconnect();
});

it("erlaubt die Selbstregistrierung und belastet konkurrierende und wiederholte Aufrufe nur einmal", async () => {
  const model = vi.fn(async () => "<h1>Test</h1>");
  const getModel = () => model;
  const input = { requestKey: randomUUID(), prompt: "Erstelle eine Testseite" };

  await expect(registerTutor(unverified)).rejects.toMatchObject({ code: "unauthenticated" });
  await expect(generateWebsite(tutor, input, getModel)).rejects.toMatchObject({ code: "tutor_required" });
  await expect(Promise.all([registerTutor(tutor), registerTutor(tutor)]))
    .resolves.toEqual([{ points: 0 }, { points: 0 }]);
  await database().tutorWallet.create({ data: { userId: otherTutor, points: 1 } });
  await database().tutorWallet.update({ where: { userId: tutor }, data: { points: 1 } });

  const inputs = [input, { ...input, requestKey: randomUUID() }];
  const results = await Promise.allSettled(inputs.map((item) => generateWebsite(tutor, item, getModel)));
  expect(results.filter((result) => result.status === "fulfilled")).toHaveLength(1);
  expect(results.find((result) => result.status === "rejected")).toMatchObject({
    reason: { code: "insufficient_points" },
  });
  const successfulInput = inputs[results.findIndex((result) => result.status === "fulfilled")];
  await expect(generateWebsite(tutor, successfulInput, getModel)).resolves.toEqual({ html: "<h1>Test</h1>", created: false });
  await expect(generateWebsite(tutor, { ...successfulInput, prompt: "Anderer Text" }, getModel))
    .rejects.toMatchObject({ code: "request_key_conflict" });
  expect(model).toHaveBeenCalledTimes(1);
  await expect(registerTutor(tutor)).resolves.toEqual({ points: 0 });
  await expect(generateWebsite(otherTutor, successfulInput, getModel)).resolves.toMatchObject({ created: true });
  await expect(tutorBalance(otherTutor)).resolves.toEqual({ points: 0, generationCost: 1 });
});

it("erstattet Modellfehler und abgelaufene Reservierungen genau einmal", async () => {
  const input = { requestKey: randomUUID(), prompt: "Test" };
  const failedModel = vi.fn(async () => { throw new Error("Testfehler"); });
  await database().tutorWallet.create({ data: { userId: refundTutor, points: 1 } });
  const previous = await tutorBalance(refundTutor);
  await expect(generateWebsite(refundTutor, input, () => failedModel)).rejects.toMatchObject({ code: "generation_failed" });
  await expect(generateWebsite(refundTutor, input, () => failedModel)).rejects.toMatchObject({ code: "generation_failed" });
  expect(failedModel).toHaveBeenCalledTimes(1);
  await expect(tutorBalance(refundTutor)).resolves.toEqual(previous);

  await database().tutorWallet.update({
    where: { userId: refundTutor },
    data: {
      points: { decrement: 1 },
      runs: { create: { requestKey: randomUUID(), promptHash: "fixture", expiresAt: new Date(0) } },
    },
  });
  await expect(generateWebsite(refundTutor, input, () => failedModel)).rejects.toMatchObject({ code: "generation_failed" });
  await expect(tutorBalance(refundTutor)).resolves.toEqual(previous);
});

it("schützt die API und sendet nur den Prompt an den konfigurierten Modelldienst", async () => {
  const mockAccount = vi.mocked(account);
  const localOrigin = "https://benconnect.example.test";
  vi.stubEnv("APP_ORIGIN", localOrigin);
  vi.stubEnv("WEBSITE_AI_URL", "https://model.example.test/generate");
  vi.stubEnv("WEBSITE_AI_API_KEY", "isolated-test-key");
  const fetchModel = vi.fn(async () => Response.json({ html: "<h1>Test</h1>" }));
  vi.stubGlobal("fetch", fetchModel);

  const context = (action: string) => ({ params: Promise.resolve({ path: ["website-ai", action] }) });
  const post = (action: string, origin: string, body: unknown) => POST(new Request(
    `${localOrigin}/api/v1/website-ai/${action}`,
    { method: "POST", headers: { origin }, body: body === undefined ? undefined : JSON.stringify(body) },
  ), context(action));
  const balanceRequest = new Request(`${localOrigin}/api/v1/website-ai/balance`);
  const input = { requestKey: randomUUID(), prompt: "Testentwurf" };

  mockAccount.mockResolvedValue(null);
  expect((await GET(balanceRequest, context("balance"))).status).toBe(401);
  expect((await post("tutors", localOrigin, undefined)).status).toBe(401);
  expect((await post("tutors", "https://other.example.test", undefined)).status).toBe(403);
  expect((await post("generations", "https://other.example.test", input)).status).toBe(403);
  expect(fetchModel).not.toHaveBeenCalled();

  mockAccount.mockResolvedValue({
    id: routeTutor, emailVerified: true, name: "Test", email: "tutor@example.test",
    createdAt: new Date(0), updatedAt: new Date(0),
  });
  expect((await post("tutors", localOrigin, undefined)).status).toBe(403);
  expect((await GET(balanceRequest, context("balance"))).status).toBe(403);
  await database().tutorApplication.create({
    data: {
      userId: routeTutor, agreementVersion: "2026-12-15",
      status: "APPROVED", requiresGuardianConsent: false,
    },
  });
  expect((await post("tutors", localOrigin, { userId: unverified })).status).toBe(422);
  await expect(tutorBalance(routeTutor)).rejects.toMatchObject({ code: "tutor_required" });
  const registration = await post("tutors", localOrigin, undefined);
  expect(registration.status).toBe(200);
  await expect(registration.json()).resolves.toEqual({ points: 0 });
  expect((await post("generations", localOrigin, { ...input, userId: tutor })).status).toBe(422);
  const insufficient = await post("generations", localOrigin, input);
  expect(insufficient.status).toBe(409);
  await expect(insufficient.json()).resolves.toEqual({ error: { code: "insufficient_points" } });
  expect(fetchModel).not.toHaveBeenCalled();

  await database().tutorWallet.update({ where: { userId: routeTutor }, data: { points: 1 } });
  const result = await post("generations", localOrigin, input);
  expect(result.status).toBe(201);
  expect(result.headers.get("cache-control")).toBe("private, no-store");
  await expect(result.json()).resolves.toEqual({ html: "<h1>Test</h1>" });
  expect(fetchModel).toHaveBeenCalledWith(
    new URL("https://model.example.test/generate"),
    expect.objectContaining({ body: JSON.stringify({ prompt: input.prompt }), redirect: "error" }),
  );
  expect((await post("generations", localOrigin, input)).status).toBe(200);
  expect(fetchModel).toHaveBeenCalledTimes(1);
  await expect(tutorBalance(routeTutor)).resolves.toMatchObject({ points: 0 });
});
