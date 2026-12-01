// Supabase Edge Function `ai-chat`: the protected entry point between the
// NutriVision app and Gemini. The Gemini key lives only here, as a secret.
//
// Secrets (set by the owner, never committed):
//   GEMINI_API_KEY      key from Google AI Studio
//   GEMINI_MODEL        Gemini model id to call (checked in AI Studio)
//   FIREBASE_PROJECT_ID the Firebase project id, to verify the user's token
//
// The app sends the user's Firebase ID token in `x-firebase-token`. The
// function stores nothing and never logs prompts or replies.

import { createRemoteJWKSet, jwtVerify } from "npm:jose@5";
import { buildGeminiBody, parseGeminiReply, parseRequest } from "./logic.ts";

const FIREBASE_JWKS = createRemoteJWKSet(
  new URL(
    "https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com",
  ),
);
const GEMINI_TIMEOUT_MS = 10_000;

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
  const request = parseRequest(raw);
  if (typeof request === "string") return json(400, { error: request });

  let response: Response;
  try {
    response = await fetch(
      `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`,
      {
        method: "POST",
        headers: { "Content-Type": "application/json", "x-goog-api-key": apiKey },
        body: JSON.stringify(buildGeminiBody(request)),
        signal: AbortSignal.timeout(GEMINI_TIMEOUT_MS),
      },
    );
  } catch {
    return json(504, { error: "upstream_timeout" });
  }
  if (response.status === 429) return json(429, { error: "quota" });
  if (!response.ok) return json(502, { error: "upstream_error" });

  const reply = parseGeminiReply(
    await response.json().catch(() => null),
    new Set(request.candidates.map((c) => c.id)),
  );
  if (reply === null) return json(502, { error: "bad_reply" });
  return json(200, { reply: reply.reply, recipeId: reply.recipeId });
});
