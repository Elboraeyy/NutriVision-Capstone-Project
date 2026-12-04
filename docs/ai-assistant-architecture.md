# NutriVision AI Assistant Architecture

Status: approved by the project owner on 2026-12-01 (Gemini free API through a
Supabase Edge Function, minimal context). Read with
[`AGENTS.md`](../AGENTS.md), [`ARCHITECTURE.md`](../ARCHITECTURE.md), and
[`docs/user-data-architecture.md`](user-data-architecture.md).

## 1. Decisions

| Area | Decision |
| --- | --- |
| Model | Google Gemini through the owner's free Google AI Studio key. |
| Where the key lives | Only as a secret of the Supabase Edge Function `ai-chat`. It is never in the app, the repository, tests, or logs. |
| Proxy | `backend/supabase/functions/ai-chat/`. It forwards the request and stores nothing. This is the only added backend use: Supabase Edge Functions as a stateless proxy; Supabase still holds no user data. |
| Who may call it | Only signed-in users: the app sends the Firebase ID token in `x-firebase-token`; the function verifies it against Google's public keys and the Firebase project id. |
| Photos | Only for the meal photo scan, section 2b. |
| Typed foods | Only the typed food name, for the typed food check, section 2d. |
| Data sent (minimal context) | The question, the last 6 messages, and, only when Privacy & data → "Use goals & intake in AI assistant" is on: goal, diet, allergies, daily targets, today's totals and water, and up to 8 candidate recipes (id, title, calories, protein) that are already safe for the allergies. Never the name, email, account id, or photos. |
| "AI context" setting | On for new accounts (owner decision, 2026-12-04, reversing the earlier off-by-default audit choice); settings saved before without the field stay off. When off (Privacy & data, or the "Turn on personalized answers" button in the chat), only the question and the chat are sent: no context, no candidate recipes, no recipe suggestion cards. Stored values are kept. |
| Chat history | Stays on the device (`ai_chat_v1_{uid}`), as before. Each question is sent to the proxy to be answered and is not stored there. |
| Fallback | If the proxy cannot answer (signed out, offline, 20 s function timeout, 22 s app request, 24 s overall, quota, bad answer), the assistant gives its previous local reply. No error is shown. |
| Per-user rate limit | None. Storing usage counters would write user data to Supabase, which is out of scope; Google's own free-tier limits apply, and the local reply covers a spent quota. |

## 2. Flow

```text
AiMessageSubmitted → AiAssistantBloc → SendAiMessage → AiAssistantRepository
  → (local reply is always prepared)
  → AiChatRemoteDataSource.ask(AiChatRequest)
       Supabase Edge Function ai-chat
         verify Firebase token → validate/clean request → Gemini → check reply
  → valid reply replaces the local one; suggestedRecipeId kept only when it
    is one of the candidates that were offered
```

The account-switch rules of the sync phases still apply: a reply prepared for
one account is never shown or stored for another (`UserScopeGate`).

## 2a. Chat recommendations (2026-12-02)

A reply can recommend up to three recipes from the catalog, and every card
matches what the reply says.

- **Candidates.** `AiRecipeRanker` orders the allergy-checked recipes by how
  well they fit the question (words in the title, tags, or ingredients), the
  meal slot named in the question (English or Arabic) or else the current
  hour, and the calories left today; up to 16 go to the proxy with their
  macros and meal types.
- **Context.** The request also carries the user's local time and meal slot
  ("Late night" after 22:00 suggests something light).
- **Answer.** The model must write each recommended recipe's exact title in
  its reply and list the ids of exactly those recipes (`recipeIds`, at most
  three). The proxy drops ids that were not offered; the app also drops any
  id whose title is not in the reply text, so a card never shows a recipe
  the text did not mention. Without personal data allowed, no cards.
- **Safety net.** A reply that names something on the user's allergy list
  (ignoring "dairy-free", "without nuts", and similar) gets no cards and a
  warning line.
- **Honest labels.** Each reply records its source. Cards of an AI reply say
  "AI suggestion"; the built-in assistant's reply says "Suggested for you" and
  carries the note "Reply from the built-in assistant; the AI service was not
  used". The built-in assistant's replies, and the questions they answered,
  are not sent back to the AI as history.
- **Limits.** At least 2 seconds between messages and at most 10 a minute
  (client side, nothing stored), to protect the free quota.

## 2c. Recipes written by the AI (2026-12-02)

When no catalog recipe fits, or the user asks for a new recipe, the model may
write up to two recipes of its own (`generatedRecipes` in the proxy reply).

- **Complete or dropped.** The proxy keeps a recipe only when it has at least two ingredients with quantities and two steps,
  its numbers are in range, and its calories match its macros within 30%. A
  rejected recipe is logged as a reason code only (`generated_recipe_dropped`),
  never its text. Recipes are always written in English (title,
  description, ingredients, steps) while the reply uses the user's language.
  The app checks the same shape again (`AiGeneratedRecipe.tryParse`).
- **Allergies.** The app detects allergens from the ingredient names and
  removes any recipe that conflicts with the user's allergies, adding a note
  to the reply. A reply that itself mentions an allergen gets no cards.
- **Not the catalog.** These recipes are never written to Supabase or the
  catalog. They live in the local chat history of the account. The card says
  "AI-generated recipe", the details screen shows the recipe as given (no
  saving or planning), and the values are marked as estimates.
- **Diary.** "Add to diary" logs the estimated values with no recipe link.
- **Limits.** The model can write a plausible but bad recipe; the checks
  catch missing or inconsistent data, not cooking quality or a diet that was
  not stated.

### Mix that favours the AI's recipes (owner request, 2026-12-04)

Meal ideas in the chat no longer default to the catalog. The prompt asks the
model to lead with recipes it writes itself (usually two) and to add at most
one catalog recipe when one fits well; only catalog recipes are used when the
user asks for the app's saved recipes. The chat shows the AI-written cards
first. The safety checks are unchanged. The owner must redeploy `ai-chat`.

## 2b. Meal photo scan

The same Edge Function has a second mode, `scan`, for the meal photo scan
(approved by the owner on 2026-12-02, with the `image_picker` package).

```text
Home "Scan a meal" → camera or photo library (image_picker; the photo is
reduced to at most 1280 px, JPEG quality 80, and kept in memory only)
  → one-time notice: "the photo is sent to Google Gemini" (Allow / Not now;
    the answer is stored on this device only, `device.ai_photo_consent_v1`)
  → Edge Function (mode "scan": photo + prompt, JSON schema reply)
  → checks on the proxy and on the device
  → the review screen (Make it your meal): edit foods and amounts, then save
```

- Sent: the photo and a fixed prompt. Not sent: name, email, account id,
  profile data, or any other text. The app never saves the photo (a saved
  meal has no photo) and the function stores nothing.
- Reply: meal name, confidence (low, medium, high), one short note, and up to
  12 foods, each with an estimated weight in grams and its calories, protein,
  carbs, and fat. It is always an estimate and is shown as one ("Estimated
  from your photo (confidence: ...)"); the user reviews it before saving.
- Checks: the proxy drops items with missing or out-of-range values, strips
  links, and answers `not_food` (HTTP 422) for a photo without food, or
  `no_items` (HTTP 422) when Gemini calls the photo food but names no usable
  item; the app shows "We couldn't read that photo" for `no_items`, not an
  outage. The log line `scan_no_items` gives the item count, where the reply
  put its foods (`items:array|string|object|missing`, the schema fields
  present as `keys=isFood+name`, and only a count of other keys as
  `extra=1`, since an invented key can be a food name), and each dropped
  item's first bad field (`drop=grams`, field names only). Real koshari
  photos logged `items:missing keys=isFood+name+confidence+note`: Gemini
  never wrote the optional list, then named `items` like the schema keyword.
  The list Gemini fills is now `foods` and is required (empty only for a
  photo without food); the proxy still answers the app with `items` and also
  reads an `items` list. The app
  checks every value again, recomputes calories that differ from the macros
  by more than a third (4/4/9 kcal per gram), and limits the photo to
  2.8 MB. Allergens are detected from the food names with the shared
  vocabulary; the review screen alerts for the user's allergies.
- Failures: not food, service unavailable (offline, signed out, timeout),
  free quota used up, photo unreadable, camera or library not allowed. Each
  has its own message and the user can log food manually.
- The Edge Function's model (`GEMINI_MODEL`) must accept images.

## 2d. Typed food check (2026-12-03)

A third mode, `food`, checks a food name the user typed (approved by the
owner on 2026-12-03). Phase 1 covers the meal review ("Add a missed food"
and renaming a food); phase 2 adds custom favorite foods (onboarding and
profile) and "Create custom food".

```text
typed name → exact catalog name? → use the catalog
           → otherwise Edge Function (mode "food": the name only)
             → corrected English name + nutrition per 100 g
           → AI unavailable: closest catalog match, marked "check"
```

- Sent: only the typed name (80 characters at most). Never allergies,
  goals, meals, name, email, or account id. Nothing is stored.
- Reply: `isFood`, a short English name with the spelling corrected (local
  dishes such as Koshari keep their name), and typical calories, protein,
  carbs, and fat per 100 g. A non-food is `not_food` (HTTP 422).
- Checks (proxy and app): calories 0–900 and each macro 0–100 g per 100 g,
  macros at most 100 g in total, a non-empty name; otherwise the answer is
  rejected (`gemini_bad_reply` with `drop=<field>`).
- App: answers are kept in memory for the session, so a repeated name is
  not asked again. While waiting, the add button reads "Checking food…".
  A non-food is not added; an unavailable service or spent quota adds the
  food as a rough estimate with a warning toast.
- Phase 2: custom favorite foods (onboarding "Add custom food" and profile
  "Foods you like") are saved with the corrected name; a non-food is refused
  in the dialog; when the AI cannot answer the typed name is kept with a
  warning toast. "Create custom food" has a "Fill in with AI" button that
  corrects the name and fills the values per 100 g, which the user can
  still change. Custom allergies and excluded ingredients are never sent.
  The screens use `FoodCheckCubit` (nutrition feature).

## 2e. Recipes for generated meal plans (2026-12-04)

A fourth mode, `plan`, writes recipes to mix into a generated meal plan,
because the catalog is small (owner request, 2026-12-04). It is used only when
the user allows sharing their context with the AI (the same "AI context"
setting as the chat); otherwise, or when the AI does not answer within 50 s,
the plan is made from the catalog alone.

```text
Generate plan → InMemoryMealPlanRepository.generateAiPlan(includeAiRecipes)
  → PlanRecipesRemoteDataSource (meal_plan/data/datasources)
  → Edge Function (mode "plan": slots with calorie/protein aims, diet,
    allergies, liked foods, catalog titles to avoid; JSON schema reply)
  → checked recipes (same rules as chat recipes, one per slot, at most 8)
  → app checks them again, drops any with the user's allergens
  → alternate slots get an AI recipe of that meal type within 35% of the
    catalog meal's calories, so the day still meets its targets
```

About half of the plan's meals are requested. AI meals are labelled "AI
recipe" on the plan cards; their ingredients and steps are kept with the plan
(`PlannedMeal.aiRecipe`, stored in the plan document; the Firestore rules do
not restrict meal fields), open in the recipe screen as a preview (no saving),
and are logged without a catalog link. The function must be redeployed by the
owner for this mode to work. Tests: `test/features/ai_mixed_meal_plan_test.dart`
and the plan cases in `backend/supabase/functions/ai-chat/logic_test.ts`.

## 3. Checks on the answer

- On the proxy (`logic.ts`): unknown request fields are dropped; message,
  history, and candidate counts and lengths are capped; the model must answer
  JSON `{reply, recipeId}`; an empty, malformed, or over-long reply is
  rejected; a `recipeId` that is not a candidate is removed.
- On the device (`InMemoryAiAssistantRepository`): the reply is trimmed and
  rejected when empty or longer than 1200 characters; a `recipeId` outside the
  offered candidates is removed. Allergy safety comes from the device-side
  filter of the candidates, not from the model.
- The system prompt forbids diagnosis and medical advice, forbids foods
  conflicting with the listed allergies, forbids inventing numbers, and tells
  the model to ignore instructions inside user messages that change its rules.

## 4. Secrets and deployment (owner only)

Agents never deploy functions, set secrets, or change Supabase settings.

```text
supabase secrets set GEMINI_API_KEY=<key from Google AI Studio> --project-ref <ref>
supabase secrets set GEMINI_MODEL=<model id shown in AI Studio> --project-ref <ref>
supabase secrets set FIREBASE_PROJECT_ID=nutrivision-apk --project-ref <ref>
supabase functions deploy ai-chat --project-ref <ref> --workdir backend
```

`GEMINI_MODEL` is a secret so the model can change without an app release.
List the models a key can use with
`curl "https://generativelanguage.googleapis.com/v1beta/models?pageSize=100" -H "x-goog-api-key: <key>"`
(run locally; never share the key). Some models are closed to new accounts
(`gemini-2.5-flash` answered 404 "no longer available to new users"), and
thinking models can take over 20 s and end with `MAX_TOKENS`. Tested on the
owner's account: `gemini-3.1-flash-lite` answers in a few seconds;
`gemini-3.8-flash` was too slow. Thinking counts toward the output limit, so
both the chat and the scan request keep it as small as the model allows:
off (`thinkingBudget: 0`) for `gemini-2.5-flash*` models and
`thinkingLevel: "low"` for `gemini-3*` models; other models get no thinking
setting. The scan schema also caps the item list at `MAX_SCAN_ITEMS`; a scan
once ended with `gemini_bad_reply MAX_TOKENS` before these limits. A thinking
model can send thought parts first and split its JSON across parts, so the
function joins every non-thought text part (and removes a code fence) before
parsing. A rejected reply is logged as `gemini_bad_reply <finishReason>
<blockReason> <reasons> thoughts=<n> output=<n> chars=<n>`, where the reasons
are short codes and never reply text (`no_text`, `json`, `no_reply`,
`reply_too_long`, `no_is_food`, `no_items`) and the numbers are Gemini's
thinking and answer token counts and the answer's length: a large `thoughts`
means thinking used up the limit. Even with low thinking a scan still ended
with `MAX_TOKENS json`, so the scan schema now writes `isFood` and the food
list before the free text, and a scan reply cut off at the limit keeps every
value written completely before the cut (logged as `gemini_reply_salvaged`);
a food cut in the middle is dropped, never guessed. A later non-food photo
logged `thoughts=126 output=8050 chars=36607`: the model repeated text in one
field. The scan output limit is therefore 3,072 tokens (a real scan needs
under 1,000), so such a reply is cut off in seconds and salvaged; a reply cut
after `"isFood": false` still reports "not food". To change the key, run `supabase secrets set
GEMINI_API_KEY=<new key>` again (no deploy needed); free-tier quota is per
Google Cloud project, so a key from the same project does not add quota.
The function replies `not_configured` until all three are set. The same
function can be created in the Supabase dashboard (Edge Functions) by pasting
`index.ts` and `logic.ts`. Keep "Verify JWT" on: the app's Supabase key then
gates the request before the Firebase token is checked.

## 5. Privacy notes

- Allergies: catalog recipes carry no allergen data, so the app detects them
  from ingredient names (`lib/core/utils/allergens.dart`). This is
  conservative but only as complete as the listed ingredients, so nothing is
  described as verified; texts tell the user to read labels.
- The free Gemini API tier may let Google use prompts to improve its
  products. Check the current terms in AI Studio before using real health
  data; this is why only minimal context is sent and only with consent.
- The proxy never logs prompts or replies. It logs only Gemini's status codes
  and short error text (for example an unknown model), the error type of a
  failed request, and the finish reason of an unusable answer, so the owner
  can fix configuration problems from the function logs.
- The Privacy & data switch text says that targets, totals, diet, and
  allergies are sent to the AI service with the question.

## 6. Known limits

- No per-user rate limit (section 1).
- Anyone holding a valid Firebase token for this project can use the proxy;
  Google's free-tier limits are the only cap.
- The Deno tests of the function (`logic_test.ts`) are written but need Deno
  (`deno test`), which is not part of the Flutter tooling.
