import { z } from "zod";
import { database } from "@benconnect/core/db";
import { bookingInput } from "@benconnect/core/booking-input";
import { BookingError, bookingDetails, cancelBooking, reserveRoom } from "@benconnect/core/bookings";
import { languageFromHeaders } from "@benconnect/core/language";
import { listRooms } from "@benconnect/core/rooms";
import { registerTutor, generateWebsite, generationInput, tutorBalance, WebsiteAiError } from "@benconnect/core/website-ai";
import { readBoundedJson, websiteModel } from "../../../../lib/website-ai";
import { account } from "../../../../lib/session";

type Context = { params: Promise<{ path?: string[] }> };
function response(body: unknown, status = 200) {
  return Response.json(body, { status, headers: { "Cache-Control": "private, no-store" } });
}
function error(code: string, status: number) { return response({ error: { code } }, status); }

async function handle(request: Request, { params }: Context) {
  try {
    if (request.method === "POST" && request.headers.get("origin") !== process.env.APP_ORIGIN) {
      return error("invalid_origin", 403);
    }
    const user = await account();
    if (!user) return error("unauthenticated", 401);
    const [resource, id, action, ...extra] = (await params).path ?? [];
    if (extra.length) return error("not_found", 404);

    if (resource === "website-ai") {
      const tutor = await database().tutorApplication.findUnique({
        where: { userId: user.id }, select: { status: true },
      });
      if (tutor?.status !== "APPROVED") return error("tutor_required", 403);
    }
    if (request.method === "GET") {
      if (resource === "website-ai" && id === "balance" && !action) {
        return response(await tutorBalance(user.id));
      }
      if (resource === "rooms" && !id) {
        return response(await listRooms((new URL(request.url).searchParams.get("q") ?? "").trim().slice(0, 80)));
      }
      if (resource === "bookings" && !action) {
        if (!id) return response(await database().roomBooking.findMany({
          where: { userId: user.id }, orderBy: { start: "desc" }, take: 50, select: bookingDetails,
        }));
        if (!z.uuid().safeParse(id).success) return error("not_found", 404);
        const item = await database().roomBooking.findFirst({ where: { id, userId: user.id }, select: bookingDetails });
        return item ? response(item) : error("not_found", 404);
      }
    }
    if (request.method === "POST" && resource === "website-ai" && id === "generations" && !action) {
      const parsed = generationInput.safeParse(await readBoundedJson(request, 25_000).catch(() => null));
      if (!parsed.success) return error("invalid_generation", 422);
      const { html, created } = await generateWebsite(user.id, parsed.data, websiteModel);
      return response({ html }, created ? 201 : 200);
    }
    if (request.method === "POST" && resource === "website-ai" && id === "tutors" && !action) {
      if (request.body !== null) return error("invalid_tutor_registration", 422);
      return response(await registerTutor(user.id));
    }
    if (request.method === "POST" && resource === "bookings") {
      if (!id) {
        const parsed = bookingInput.safeParse(await request.json().catch(() => null));
        if (!parsed.success) return error("invalid_booking", 422);
        const result = await reserveRoom(user.id, parsed.data, languageFromHeaders(request.headers));
        return response(result.booking, result.created ? 201 : 200);
      }
      if (action === "cancel" && z.uuid().safeParse(id).success) {
        await cancelBooking(user.id, id);
        return new Response(null, { status: 204 });
      }
    }
    return error("not_found", 404);
  } catch (cause) {
    if (cause instanceof BookingError || cause instanceof WebsiteAiError) return error(cause.code, cause.status);
    console.error(JSON.stringify({ event: "api_request_failed" }));
    return error("service_unavailable", 503);
  }
}
export const GET = handle;
export const POST = handle;
