import { toNextJsHandler } from "better-auth/next-js";
import { auth } from "@benconnect/core/auth";

export function GET(request: Request) { return toNextJsHandler(auth()).GET(request); }
export function POST(request: Request) { return toNextJsHandler(auth()).POST(request); }
