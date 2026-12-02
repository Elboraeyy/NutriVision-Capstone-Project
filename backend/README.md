# NutriVision protected backend boundary

This folder is the planned home for server-side entry points that must not run
inside the Flutter client:

- API-key protected nutrition lookups.
- AI provider calls and prompt orchestration.
- Retrieval and context building.
- AI output schema validation and safety filters.
- Server-side aggregation or scheduled jobs.

The one active server-side entry point is the Supabase Edge Function
`supabase/functions/ai-chat/` (Gemini proxy, approved by the owner on
2026-12-01); see
[`docs/ai-assistant-architecture.md`](../docs/ai-assistant-architecture.md).
It answers chat questions and, in `scan` mode, meal photos. It is a stateless proxy: it stores nothing and keeps the model key as a
secret. The other folders below remain a documented scaffold. Select a
provider with the owner before adding other runtime code.

The app already uses Firebase Authentication, Cloud Firestore (per-user data
under `users/{uid}`), and Supabase (read-only recipe catalog) directly from the
client; see [`docs/user-data-architecture.md`](../docs/user-data-architecture.md).
Account deletion is client-side by owner decision, so nothing here is
required for it.

## Security rules

- Never commit secrets, service accounts, or production tokens.
- Keep user health data minimal and redact it from logs.
- Validate every external response and AI response.
- Keep provider credentials in the deployment environment.
- Add rate limits, timeout handling, and an explicit unavailable fallback.

## Folders

```text
backend/
  supabase/functions/ai-chat/  Gemini proxy (index.ts, logic.ts, tests)
  functions/  protected HTTP or callable entry points (planned)
  prompts/    versioned prompts without credentials
  schemas/    request/response and AI output schemas
  tests/      backend and AI evaluation tests
```
