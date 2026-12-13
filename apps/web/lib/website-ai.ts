import { z } from "zod";
import { WebsiteAiError } from "@benconnect/core/website-ai";

export async function readBoundedJson(message: Request | Response, maxBytes: number): Promise<unknown> {
  const reader = message.body?.getReader();
  if (!reader) throw new Error("Missing JSON body");
  const decoder = new TextDecoder("utf-8", { fatal: true });
  let size = 0;
  let json = "";
  try {
    for (;;) {
      const { done, value } = await reader.read();
      if (done) return JSON.parse(json + decoder.decode());
      size += value.byteLength;
      if (size > maxBytes) throw new Error("JSON body too large");
      json += decoder.decode(value, { stream: true });
    }
  } finally {
    void reader.cancel().catch(() => undefined);
    reader.releaseLock();
  }
}

const modelOutput = z.object({ html: z.string().trim().min(1).max(200_000) });

export function websiteModel() {
  const endpoint = URL.parse(process.env.WEBSITE_AI_URL ?? "");
  const apiKey = process.env.WEBSITE_AI_API_KEY;
  if (endpoint?.protocol !== "https:" || endpoint.username || endpoint.password || !apiKey?.trim()) {
    throw new WebsiteAiError("model_unavailable", 503);
  }

  return async (prompt: string) => {
    const result = await fetch(endpoint, {
      method: "POST",
      headers: { "content-type": "application/json", authorization: `Bearer ${apiKey}` },
      body: JSON.stringify({ prompt }),
      cache: "no-store",
      redirect: "error",
      signal: AbortSignal.timeout(25_000),
    });
    if (!result.ok) {
      void result.body?.cancel().catch(() => undefined);
      throw new Error("Website model request failed");
    }
    return modelOutput.parse(await readBoundedJson(result, 1_300_000)).html;
  };
}
