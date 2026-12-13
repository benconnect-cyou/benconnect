import type { NextConfig } from "next";

const config: NextConfig = {
  transpilePackages: ["@benconnect/core"],
  serverExternalPackages: ["@node-rs/argon2", "pg", "nodemailer"],
  poweredByHeader: false,
};
export default config;
