# AI Assistant (Gemini) Test Plan

## Scope

The AI assistant answers through Gemini via the Supabase Edge Function
`ai-chat`, with the local rule-based reply as the fallback. Specification:
[`docs/ai-assistant-architecture.md`](../../../docs/ai-assistant-architecture.md).
No Firebase, Supabase configuration, `firestore.rules`, or `pubspec.yaml`
change.

- `backend/supabase/functions/ai-chat/` (`index.ts`, `logic.ts`,
  `logic_test.ts`).
- `AuthRepository.getIdToken()` (Firebase ID token for the proxy).
- `lib/features/ai_assistant/data/`: `AiChatRequest` models,
  `AiChatRemoteDataSource` and `SupabaseAiChatRemoteDataSource`, and the
  remote step in `InMemoryAiAssistantRepository`
  (`profileRepository` for "AI context", `remote`, `remoteTimeout`).
- `lib/main.dart` creates the data source; `NutriVisionApp` receives it
  (`aiChatRemoteDataSource`). Without it (tests) the assistant is local only.
- Privacy & data → "Use goals & intake in AI assistant": the subtitle now says
  what is sent.

## Verification Cases

1. A valid remote reply replaces the local one and is stored in the history.
2. The request has the question, up to 6 earlier messages, and minimal
   context; it never contains the email or account id.
3. Candidate recipes are the safe recommended ones (at most 8).
4. With "AI context" off, no context and no candidates are sent.
5. A recipe id outside the candidates is dropped; a candidate id becomes the
   suggestion card.
6. Quota, offline, an empty or over-long reply, or no answer within the
   timeout falls back to the local reply.
7. Signed out (guest) never calls the proxy.
8. An account switch while the proxy answers keeps the question for the first
   account only and shows nothing for the second.
9. Without a proxy the local reply is unchanged.
10. `getIdToken()` returns the token while signed in and null otherwise.
11. On the proxy: bad requests rejected, unknown fields and personal data
    dropped, history and candidates capped, replies and recipe ids checked.

Executable tests: `test/features/ai_remote_chat_test.dart` (cases 1–9; with
the remote step stubbed out, 7 of the 13 cases failed, and the rest guard the
fallback and the local reply), `test/features/firebase_auth_test.dart` ("ID
token for protected services", case 10), and
`backend/supabase/functions/ai-chat/logic_test.ts` (case 11, Deno; written but
not run in this environment).

## Chat recommendations (2026-12-02)

Cases: several recipes become several cards, each only when its title is in
the reply; candidates follow the question, the slot, and the calories left;
the request carries the local time and meal slot; the built-in assistant's
replies are not sent as history; allergen mentions give a warning and no
cards ("peanut-free" does not); labels say AI or built-in; each card adds its
own recipe to the diary; sends are limited to one per 2 s and 10 per minute.
Executable tests: `test/features/ai_remote_chat_test.dart`,
`test/features/ai_chat_suggestions_test.dart`, and the updated
`test/features/ai_conversation_screen_test.dart`; function side in
`logic_test.ts` (also checked with Node). After this change the function must
be deployed again.

## AI-generated recipes (2026-12-02)

Cases: a complete recipe becomes a card labelled
"AI-generated recipe" even when its title is in another language than the
reply; one with the
user's allergen is removed with a note; at most two, once each; the built-in
reply never has any; the details screen shows ingredients and steps without
saving or planning; the diary entry has no recipe link. Proxy side: missing
steps, quantities, or wrong calories drop the recipe and log a reason code. Executable tests: `test/features/ai_generated_recipes_test.dart` and
`logic_test.ts` (also checked with Node). The function must be deployed again.

## Manual check (owner, after deploying the function and secrets)

1. Signed in, ask "What should I eat for dinner?": a Gemini-style answer
   arrives within a few seconds, with a recipe card when it fits; tapping the
   card opens the recipe and "Add to diary" works.
2. Turn off "Use goals & intake in AI assistant": answers become general, with
   no recipe card.
3. Airplane mode: the assistant still answers (local reply), without an error.
4. In the Supabase dashboard (Edge Functions → ai-chat → Logs) no prompts or
   replies are logged; a call without a valid token returns 401.
5. Sign out and in as another account: its chat is empty.

### Safe recipe cards no longer hidden (owner report, 2026-12-04)

A pizza reply said "It avoids all tomato, milk, and egg ingredients". The
negation filter knew "avoid" but not "avoids" or the list after it, so the
reply was read as mentioning Eggs and Milk: every card was removed and a wrong
allergy note added. The filter now also covers "avoids/avoided", "free from",
"contains no", "excluding", and comma/and/or lists after them. AI-written
recipes are judged only by their own ingredients, so a text mention no longer
removes them (an unsafe ingredient still does). Tests in
`ai_generated_recipes_test.dart` (the four negation cases failed first; the
"scrambled eggs" note still shows).

### Ideas favour the AI's own recipes (owner request, 2026-12-04)

The chat only ever suggested catalog meals because the prompt said "Prefer
the candidate list". It now asks for a mix led by the AI's own recipes (two)
plus at most one catalog recipe, and the AI cards come first. Tests: the
prompt case in `logic_test.ts` (failed first; 46 pass under Node) and "AI-
written recipe cards come before catalog cards" in
`ai_generated_recipes_test.dart` (failed first). Manual check after the owner
redeploys `ai-chat`: ask "suggest a dinner" and see AI recipes first.
