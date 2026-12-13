import { betterAuth } from "better-auth";
import { APIError, createAuthMiddleware } from "better-auth/api";
import { emailOTP } from "better-auth/plugins";
import { prismaAdapter } from "better-auth/adapters/prisma";
import { hash, verify } from "@node-rs/argon2";
import { database } from "./db";
import { languageFromHeaders } from "./language";
import { mailConfig, sendMail } from "./mail";

export function hashPassword(password: string) {
  // The library defaults to Argon2id.
  return hash(password, { memoryCost: 19456, timeCost: 2, parallelism: 1 });
}

function pendingRegistration(email: string) {
  return database().user.findFirst({
    where: { email, emailVerified: false, isAdmin: false }, select: { id: true },
  });
}

function configureAuth() {
  const baseURL = process.env.APP_ORIGIN;
  const secret = process.env.BETTER_AUTH_SECRET;
  if (!baseURL || !secret || secret.length < 32) throw new Error("Auth-Konfiguration unvollständig");
  if (process.env.NODE_ENV === "production" && new URL(baseURL).protocol !== "https:") {
    throw new Error("HTTPS ist erforderlich");
  }
  const codeVerification = process.env.ENABLE_EMAIL_OTP === "true";
  if (codeVerification) mailConfig();
  return betterAuth({
    disabledPaths: codeVerification ? [
      "/sign-in/email-otp", "/email-otp/verify-email", "/send-verification-email", "/verify-email",
    ] : [],
    plugins: codeVerification ? [emailOTP({
      disableSignUp: true, storeOTP: "hashed", expiresIn: 300, allowedAttempts: 3,
      async sendVerificationOTP({ email, otp, type }, ctx) {
        if (type !== "forget-password" || !await pendingRegistration(email)) return;
        const en = languageFromHeaders(ctx?.headers ?? ctx?.request?.headers) === "en";
        void sendMail(email, en ? "BenConnect – Verify your email address" : "BenConnect – E-Mail-Adresse bestätigen",
          en ? `Your code is: ${otp}\nIt expires in five minutes.` : `Dein Code lautet: ${otp}\nEr ist fünf Minuten gültig.`)
          .catch(() => console.error(JSON.stringify({ event: "email_otp_send_failed" })));
      },
    })] : [],
    hooks: {
      before: createAuthMiddleware(async (ctx) => {
        if (!codeVerification || ctx.path !== "/email-otp/reset-password") return;
        const email = typeof ctx.body?.email === "string" ? ctx.body.email.toLowerCase() : "";
        if (!await pendingRegistration(email)) {
          throw new APIError("BAD_REQUEST", { code: "INVALID_OTP", message: "Invalid OTP" });
        }
      }),
    },
    appName: "BenConnect", baseURL, secret,
    database: prismaAdapter(database(), { provider: "postgresql", transaction: true }),
    trustedOrigins: [baseURL],
    advanced: { ipAddress: { ipAddressHeaders: ["x-benconnect-client-ip"] } },
    rateLimit: { enabled: true, window: 60, max: 30 },
    session: { expiresIn: 7 * 24 * 60 * 60 },
    emailAndPassword: {
      enabled: true,
      disableSignUp: process.env.ENABLE_REGISTRATION !== "true",
      requireEmailVerification: true,
      minPasswordLength: 12, maxPasswordLength: 128,
      password: {
        hash: hashPassword,
        verify: ({ hash: encoded, password }) => verify(encoded, password),
      },
      revokeSessionsOnPasswordReset: true,
      sendResetPassword: async ({ user, url }, request) => {
        const en = languageFromHeaders(request?.headers) === "en";
        void sendMail(user.email, en ? "BenConnect – Reset your password" : "BenConnect – Passwort zurücksetzen",
          en ? `Set a new password: ${url}` : `Neues Passwort festlegen: ${url}`)
          .catch(() => console.error(JSON.stringify({ event: "password_reset_mail_failed" })));
      },
    },
    emailVerification: {
      sendOnSignUp: !codeVerification,
      sendVerificationEmail: async ({ user, url }, request) => {
        const en = languageFromHeaders(request?.headers) === "en";
        await sendMail(user.email, en ? "BenConnect – Verify your email address" : "BenConnect – E-Mail bestätigen",
          en ? `Verify your email address: ${url}` : `E-Mail-Adresse bestätigen: ${url}`);
      },
    },
  });
}

let instance: ReturnType<typeof configureAuth> | undefined;
export function auth() {
  return instance ??= configureAuth();
}
