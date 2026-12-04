# AI Plan Generate Test Plan

## Scope

Presentation alignment of `AiPlanGenerateScreen` (route `ai-plan-generate`,
`/meal-plan/generate?days=`) with Figma frame `206:4892` "AI Plan Generate"
(see `docs/figma/meal_plan/ai-plan-generate/design-notes.md`). Domain, data,
routes and dependencies are unchanged.

Changes:

- New `meal_plan/presentation/widgets/ai_plan_generate_widgets.dart`:
  `AiPlanInputsCard`, `AiPlanFieldLabel`, `AiPlanHelperText`,
  `AiPlanSelectField`, `AiPlanDurationPills`, `AiPlanFoodsInput`,
  `AiPlanAllergyCard`, `AiPlanSectionTitle`, `showAiPlanOptionsSheet`.
- Compatible optional parameters: `AppFlowHeader.titleMaxLines` (meals),
  `AppActionButton.icon` (core), `PlannedNutritionCard.title` (meal plan).
- `MealPlanBloc` generation/approval messages are user-safe (no raw
  exception text): "Draft plan ready. Review the meals below.", "Couldn’t
  generate a draft plan. Try again.", "Plan saved to your Weekly Meal Plan.",
  "Couldn’t save your plan. Try again."

Owner decisions (2026-11-29): Start date is display-only (today; no contract
change); draft sections stay hidden until a draft exists; approval waits for
the save, then shows a success toast and returns; no toast when one meal is
regenerated; Figma typos corrected ("Est. 450 kcal", "Add available foods").

## Verification Cases

1. The inputs card shows goal, start date, duration pills, meals per day,
   dietary preferences and available foods; the allergy card and "Generate
   draft plan" are shown; no draft sections before generating.
2. Start date is read-only (not a button) and shows today.
3. Duration pills expose the selected state; `days=7` preselects 7 days; the
   chosen duration is sent; multi-day drafts say "Showing day 1 of …".
4. Foods can be added from the search field and removed by tapping a chip;
   the list is sent to generation; an empty list shows a helper.
5. The meals per day and goal pickers update their fields; the meal pattern
   changes the generated meal count.
6. Generating shows a success toast, scrolls to "Make it your own", the meal
   cards with "Generate new meal" / "Replace from Discover", "Draft daily
   totals", the review section and "Approve & save plan".
7. A failed generation shows "Couldn’t generate a draft plan. Try again."
   without exception text and no draft.
8. "Generate new meal" swaps a draft meal without a toast.
9. "Replace from Discover" opens `recipe-search` with `replaceMealId` and
   `isDraft=true`.
10. Approving waits for the save, shows "Plan saved to your Weekly Meal
    Plan." and returns; a failed save keeps the draft and shows "Couldn’t
    save your plan. Try again."
11. No overflow at 320×568, 390×844, 430×932 and text scale 1.0 / 1.3,
    before and after generating.
12. Accessibility: section headers; fields expose name and value; pickers
    are buttons, start date is not; pills expose selected state; food chips
    say they remove the food; the allergy card reads as one label.

## Executable Proof

- [`test/features/ai_plan_generate_test.dart`](../../../test/features/ai_plan_generate_test.dart)
  covers cases 1–11.
- [`test/features/meal_plan_test.dart`](../../../test/features/meal_plan_test.dart)
  covers rendering and the `days=7` preselection.
- Case 12 is checked in review and the visual comparison.

## Known limitation

When the Meal Plan tab is mounted under this screen, its own listener also
shows the bloc's feedback (including "Swapped …" after a regenerate). That
screen is out of scope for this change.

## Update 2026-11-29 · owner UI review fixes

Supersedes "Start date is display-only/read-only" and the single-day
draft notes above.

- Start date is a button that opens a calendar (today → +1 year); the picked
  date is sent with `MealPlanAiGenerationRequested(startDate:)` and every day
  of the draft uses consecutive calendar dates from it.
- `generateAiPlan` returns one `DailyMealPlan` per selected day (1, 3 or 7);
  the bloc keeps them in `draftDays` with `selectedDraftDayIndex`. Day pills
  ("Day 1 · Mon 30") switch the reviewed day (`MealPlanDraftDayChanged`);
  meals, the date and "Day N totals" follow the selected day.
- "Generate new meal" and "Replace from Discover" change only the meal on its
  own day (meal ids are unique across the whole draft).
- "Approve & save plan" saves every day (`approvePlan(List<DailyMealPlan>)`);
  the hidden `_pendingDraftDays` list was removed. Toasts: "Plan saved to
  your Meal Plan." / "All N days saved to your Meal Plan.".

Tests: `test/features/ai_plan_generate_test.dart` (calendar and consecutive
dates, 3- and 7-day drafts, per-day review, per-day swap, multi-day approval,
no overflow with a 7-day draft) and `test/features/meal_plan_test.dart`.

## Update 2026-11-29 · draft meals open their details (owner manual test)

- Issue: draft meal cards had no tap action.
- Change: tapping a draft meal pushes its recipe (`recipe-details`) when it
  has a `recipeId`, otherwise the read-only planned meal details
  (`meal-details`, `mode=planned`). Going back returns to the same draft and
  selected day. Cards are not tappable while a meal is regenerating or the
  plan is being approved. Semantics end with "Open meal details."
- Test: day 2 of a 3-day draft; every meal opens the right screen (both
  kinds covered) and back keeps `draftDays` and `selectedDraftDayIndex`.

## AI recipes mixed into plans (owner request, 2026-12-04)

With the AI context setting on, Generate plan asks the `ai-chat` function
(mode "plan") for recipes and swaps alternate catalog meals for AI ones of the
same meal type with similar calories. Cases (`ai_mixed_meal_plan_test.dart`):
a plan mixes both kinds and says "Catalog + AI"; only slots, diet, allergies,
liked foods and catalog titles are sent; an AI recipe with the user's
allergen is never planned; without permission or offline the plan is the
catalog's; an AI meal keeps its ingredients and steps through storage, opens
as an AI recipe and is logged without a catalog link; incomplete or
implausible recipes are rejected on the device; the card shows "AI recipe".
Backend cases run with Node against `logic.ts` (46 pass; Deno not
installed). Manual check after the owner redeploys `ai-chat`: turn on AI
context, generate a 3-day plan, and see AI meals with full recipes.

## AI meals that fit, and in Generate new meal (owner report, 2026-12-04)

Plans still came out catalog-only: an AI recipe more than 35% away from the
meal it replaced, or labelled with another meal type, was dropped. AI
recipes are now portioned (½ to 2 servings, in halves) to within 25% of the
meal they replace, and any main-meal recipe may fill a main slot. When a
plan has no AI meals a toast says why ("Turn on AI context…" or "AI recipes
weren't available this time"). "Generate new meal" alternates: first an AI
meal written for that slot's share of the targets (portioned, never a
catalog title or one already offered), then the catalog's next meal; it asks
the AI only with the AI context setting on and falls back to the catalog.
Tests in `ai_mixed_meal_plan_test.dart` (portioning and alternating failed
first) and the toast case in `ai_plan_generate_test.dart`.

### Generate new meal never goes back (owner report, 2026-12-04)

Taameya → Generate (AI meal) → Generate gave Taameya again: the catalog step
skipped only the recipe in the meal id (the first one planned there), not
the meal on screen. Each planned meal now remembers every title it showed
(starting with the current one, passed by the bloc), and both the AI and the
catalog skip them; once every catalog meal was shown it starts over, never
with the one on screen. Test: "Generate new meal never returns to a meal
already shown" in `ai_mixed_meal_plan_test.dart` (failed first).

Also (owner requests, 2026-12-04): Home greets with the first name only
(`firstName`, `test/core/display_name_test.dart`), and recipe ingredient
names start with a capital (`ai_generated_recipes_test.dart`, failed first).
