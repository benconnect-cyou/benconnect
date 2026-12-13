import nodemailer from "nodemailer";

export function mailConfig() {
  const { SMTP_HOST, SMTP_PORT, SMTP_USER, SMTP_PASSWORD, MAIL_FROM } = process.env;
  if (!SMTP_HOST || !MAIL_FROM || Boolean(SMTP_USER) !== Boolean(SMTP_PASSWORD)) {
    throw new Error("SMTP-Konfiguration unvollständig");
  }
  const port = Number(SMTP_PORT || 587);
  return {
    from: MAIL_FROM,
    transport: nodemailer.createTransport({
      host: SMTP_HOST, port, secure: port === 465, requireTLS: port !== 465,
      auth: SMTP_USER ? { user: SMTP_USER, pass: SMTP_PASSWORD } : undefined,
      connectionTimeout: 10_000, greetingTimeout: 10_000, socketTimeout: 30_000,
    }),
  };
}

export async function sendMail(to: string, subject: string, text: string, messageId?: string) {
  const { from, transport } = mailConfig();
  await transport.sendMail({ from, to, subject, text, messageId });
}
