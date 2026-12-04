// Supabase Edge Function `ai-chat`: the protected entry point between the
// NutriVision app and Gemini. The Gemini key lives only here, as a secret.
//
// Modes, chosen by `mode` in the JSON body:
//   (default)  chat: a question, recent messages, optional nutrition context
//   "scan"     meal photo: one reduced photo, answered with the meal's name
//              and foods with estimated nutrition
//   "food"     typed food: only the name the user typed, answered with a
//              corrected English name and typical nutrition per 100 g
//   "plan"     meal plan: the slots to fill (meal type, calories, protein),
//              diet, allergies, liked foods and titles to avoid, answered
//              with one complete recipe per slot
//
// Secrets (set by the owner, never committed):
//   GEMINI_API_KEY      key from Google AI Studio
//   GEMINI_MODEL        Gemini model id to call (checked in AI Studio; a
//                       scan needs a model that accepts images)
//   FIREBASE_PROJECT_ID the Firebase project id, to verify the user's token
//
// The app sends the user's Firebase ID token in `x-firebase-token`. The
// function stores nothing and never logs prompts, photos, or replies.

import { createRemoteJWKSet, jwtVerify } from "npm:jose@5";
import {
  buildFoodBody,
  buildGeminiBody,
  buildPlanBody,
  buildScanBody,
  parseFoodReply,
  parseFoodRequest,
  parseGeminiReply,
  parsePlanReply,
  parsePlanRequest,
  parseRequest,
  parseScanReply,
  parseScanRequest,
  replyStats,
} from "./logic.ts";

const FIREBASE_JWKS = createRemoteJWKSet(
  new URL(
    "https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com",
  ),
);
const CHAT_TIMEOUT_MS = 20_000;
const SCAN_TIMEOUT_MS = 30_000;
const FOOD_TIMEOUT_MS = 12_000;
const PLAN_TIMEOUT_MS = 40_000;

function json(status: number, body: Record<string, unknown>): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

async function verifiedUser(req: Request, projectId: string): Promise<boolean> {
  const token = req.headers.get("x-firebase-token");
  if (!token) return false;
  try {
    await jwtVerify(token, FIREBASE_JWKS, {
      issuer: `https://securetoken.google.com/${projectId}`,
      audience: projectId,
    });
    return true;
  } catch {
    return false;
  }
}

type GeminiResult = { data: unknown } | { failure: Response };

/** Calls Gemini; on failure returns the response to send back to the app. */
async function callGemini(
  apiKey: string,
  model: string,
  body: Record<string, unknown>,
  timeoutMs: number,
): Promise<GeminiResult> {
  let response: Response;
  try {
    response = await fetch(
      `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`,
      {
        method: "POST",
        headers: { "Content-Type": "application/json", "x-goog-api-key": apiKey },
        body: JSON.stringify(body),
        signal: AbortSignal.timeout(timeoutMs),
      },
    );
  } catch (error) {
    // Only the error type is logged (for example TimeoutError), never the
    // prompt, the photo, or the key.
    console.error("gemini_request_failed", error instanceof Error ? error.name : "unknown");
    return { failure: json(504, { error: "upstream_timeout" }) };
  }
  if (response.status === 429) {
    console.error("gemini_quota");
    return { failure: json(429, { error: "quota" }) };
  }
  if (!response.ok) {
    // Gemini's error status and short message (for example an unknown model
    // or an invalid key) help the owner fix the configuration. They do not
    // contain the user's prompt or the key.
    const detail = await response.json().catch(() => null) as
      | { error?: { status?: unknown; message?: unknown } }
      | null;
    console.error(
      "gemini_error",
      response.status,
      String(detail?.error?.status ?? ""),
      String(detail?.error?.message ?? "").slice(0, 200),
    );
    return { failure: json(502, { error: "upstream_error" }) };
  }
  return { data: await response.json().catch(() => null) };
}

/**
 * Logs why a reply was rejected: Gemini's finish reason, our reason codes,
 * and token counts. Never any text of the reply.
 */
function logBadReply(data: unknown, reasons: string[]): void {
  const root = data as
    | { candidates?: { finishReason?: unknown }[]; promptFeedback?: { blockReason?: unknown } }
    | null;
  console.error(
    "gemini_bad_reply",
    String(root?.candidates?.[0]?.finishReason ?? "no_candidate"),
    String(root?.promptFeedback?.blockReason ?? ""),
    reasons.join(","),
    replyStats(data),
  );
}

async function handleChat(raw: unknown, apiKey: string, model: string): Promise<Response> {
  const request = parseRequest(raw);
  if (typeof request === "string") return json(400, { error: request });

  const result = await callGemini(apiKey, model, buildGeminiBody(request, model), CHAT_TIMEOUT_MS);
  if ("failure" in result) return result.failure;

  const reasons: string[] = [];
  const reply = parseGeminiReply(result.data, new Set(request.candidates.map((c) => c.id)), reasons);
  if (reply === null) {
    logBadReply(result.data, reasons);
    return json(502, { error: "bad_reply" });
  }
  if (reply.droppedGenerated.length > 0) {
    console.error("generated_recipe_dropped", reply.droppedGenerated.join(","));
  }
  return json(200, {
    reply: reply.reply,
    recipeIds: reply.recipeIds,
    generatedRecipes: reply.generatedRecipes,
  });
}

async function handleScan(raw: unknown, apiKey: string, model: string): Promise<Response> {
  const request = parseScanRequest(raw);
  if (typeof request === "string") return json(400, { error: request });

  const result = await callGemini(apiKey, model, buildScanBody(request, model), SCAN_TIMEOUT_MS);
  if ("failure" in result) return result.failure;

  const reasons: string[] = [];
  const scan = parseScanReply(result.data, reasons);
  if (scan === "not_food") return json(422, { error: "not_food" });
  if (scan === null && reasons.includes("no_items")) {
    // Gemini answered, but named no food the app can use: the service works,
    // so the app asks for another photo instead of reporting an outage.
    console.warn("scan_no_items", reasons.join(","), replyStats(result.data));
    return json(422, { error: "no_items" });
  }
  if (scan === null) {
    logBadReply(result.data, reasons);
    return json(502, { error: "bad_reply" });
  }
  if (reasons.includes("salvaged")) {
    // The scan worked, but the reply hit the output limit; worth knowing.
    console.warn("gemini_reply_salvaged", replyStats(result.data));
  }
  return json(200, { scan });
}

async function handleFood(raw: unknown, apiKey: string, model: string): Promise<Response> {
  const request = parseFoodRequest(raw);
  if (typeof request === "string") return json(400, { error: request });

  const result = await callGemini(apiKey, model, buildFoodBody(request, model), FOOD_TIMEOUT_MS);
  if ("failure" in result) return result.failure;

  const reasons: string[] = [];
  const food = parseFoodReply(result.data, reasons);
  if (food === "not_food") return json(422, { error: "not_food" });
  if (food === null) {
    logBadReply(result.data, reasons);
    return json(502, { error: "bad_reply" });
  }
  return json(200, { food });
}

async function handlePlan(raw: unknown, apiKey: string, model: string): Promise<Response> {
  const request = parsePlanRequest(raw);
  if (typeof request === "string") return json(400, { error: request });

  const result = await callGemini(apiKey, model, buildPlanBody(request, model), PLAN_TIMEOUT_MS);
  if ("failure" in result) return result.failure;

  const reasons: string[] = [];
  const recipes = parsePlanReply(result.data, request, reasons);
  if (recipes === null) {
    logBadReply(result.data, reasons);
    return json(502, { error: "bad_reply" });
  }
  if (reasons.length > 0) console.warn("plan_recipes_dropped", reasons.join(","));
  return json(200, { recipes });
}

Deno.serve(async (req: Request): Promise<Response> => {
  if (req.method !== "POST") return json(405, { error: "method_not_allowed" });

  const apiKey = Deno.env.get("GEMINI_API_KEY");
  const model = Deno.env.get("GEMINI_MODEL");
  const projectId = Deno.env.get("FIREBASE_PROJECT_ID");
  if (!apiKey || !model || !projectId) return json(500, { error: "not_configured" });

  if (!(await verifiedUser(req, projectId))) return json(401, { error: "unauthorized" });

  let raw: unknown;
  try {
    raw = await req.json();
  } catch {
    return json(400, { error: "invalid_json" });
  }
  const mode = typeof raw === "object" && raw !== null ? (raw as Record<string, unknown>).mode : undefined;
  if (mode === "scan") return await handleScan(raw, apiKey, model);
  if (mode === "food") return await handleFood(raw, apiKey, model);
  if (mode === "plan") return await handlePlan(raw, apiKey, model);
  return await handleChat(raw, apiKey, model);
});
