# Typed Food Check Test Plan

## Scope

Owner request (2026-12-03): foods the user types get wrong nutrition (the
closest catalog name was used, for example "chicken liver" became "Grilled
chicken"). The AI now corrects a typed name and estimates its nutrition.
Specification:
[`docs/ai-assistant-architecture.md`](../../../docs/ai-assistant-architecture.md),
section 2d. Allergies are never sent.

Phase 1 (this plan): the Edge Function mode `food`, and the meal review
("Add a missed food" and renaming a food). Phase 2 (planned): onboarding and
profile custom favorite foods, and "Create custom food".

- Backend: `backend/supabase/functions/ai-chat/` gains `mode: "food"`
  (`parseFoodRequest`, `buildFoodBody`, `parseFoodReply` in `logic.ts`;
  `handleFood` in `index.ts`).
- Nutrition domain: `FoodEstimateException`, contract
  `FoodEstimateRepository`, use case `EstimateFoodNutrition`.
- Nutrition data: `SupabaseFoodEstimateRemoteDataSource`,
  `AiFoodEstimateRepository` (checks the values again, caches answers by
  name for the session).
- Presentation: `MealsBloc` checks typed names (`checkingFood`, `notice`,
  `noticeCounter`); the review screen shows "Checking food…" on the add
  button and the notice as a warning `AppToast`.
- `lib/main.dart` creates the real source; `NutriVisionApp` receives
  `foodEstimateRemoteDataSource`. Without it (tests) typed names keep the
  closest catalog match as before.

## Verification Cases

1. A typed food that is not exactly a catalog name is checked with the AI:
   the draft gets the corrected English name and its nutrition per 100 g;
   the typed amount is kept.
2. An exact catalog name (any letter case) uses the catalog without the AI.
3. A food picked from the catalog (it has its own values) is not sent.
4. A loose catalog match ("chicken liver" → "Grilled chicken") is not used
   when the AI can answer.
5. A name that is not a food is not added (or, when renaming, the food stays
   as it was) and a warning says "… doesn't look like a food".
6. AI unavailable or quota reached: the food is added with the typed name,
   the closest catalog match if any, marked "check", and a warning says the
   nutrition is a rough estimate (the quota message says so).
7. While the AI answers, the add button reads "Checking food…" and is
   disabled; it returns afterwards.
8. Renaming a food checks the new name the same way and keeps the amount.
9. Repository: valid answers map to `FoodNutritionItem` (category
   "Estimated", allergens detected from the name); the same name (any case or
   spacing) is asked once; not food is null; impossible values (calories
   over 900, negative or over 100 g macros, macros over 100 g in total, empty
   name) are "unavailable"; no remote is "unavailable".
10. Proxy: only the name is kept from the request (80 characters at most,
    control characters removed); the reply schema is required and small; a
    non-food is `not_food` (422); impossible values are rejected with a
    `drop=` reason.

Executable tests: `test/features/typed_food_check_test.dart` (cases 1–9) and
`backend/supabase/functions/ai-chat/logic_test.ts` (case 10, run with Node
against `logic.ts`; the Deno file itself has not been run).

## Manual check (owner, after redeploying `ai-chat`)

1. Log a meal → Add a missed food → "koshary", 300 g: the button reads
   "Checking food…", then the row shows "Koshari" with about 160 kcal per
   100 g.
2. Add "فول" (Arabic): the row shows an English name such as "Ful medames".
3. Add "my table": nothing is added; a warning says it doesn't look like a
   food.
4. Rename a food to "chicken liver": its name and nutrition change.
5. Airplane mode: the food is added with a "check" mark and a rough-estimate
   warning.

## Known limits

- Values are typical reference values, not a specific brand or recipe.
- Each new name uses one request of the free Gemini quota (repeated names
  in one session are not asked again).
