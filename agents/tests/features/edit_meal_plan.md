# Edit Meal Plan Test Plan

## Scope

Presentation alignment of `EditMealPlanScreen` (route `edit-meal-plan`) with
Figma frame `206:5118` "Edit Meal Plan" (see
`docs/figma/meal_plan/edit-meal-plan/design-notes.md`). `MealPlanBloc`,
domain, data, routes and dependencies are unchanged.

- Header: shared `MealFlowHeader` ("Back", "A good day ahead.",
  "<Weekday, Mon d, yyyy> · Daily Meal Plan").
- One scrolling body: `PlannedNutritionCard`, "On your menu", meal cards,
  footnote. The card no longer floats over the header.
- Shared `PlannedMealCard` restyled to the Figma card, so AI Plan Generate
  (draft cards) and Weekly Meal Plan (no actions) show the same card.

Owner decisions (2026-11-29): remove "Save plan changes" (every regeneration
and replacement already saves; the old button reported success before the
result) and the "Tap swap to cycle" chip.

## Verification Cases

1. The screen shows the header, the Planned nutrition card, "On your menu",
   one card per meal (slot · time, name, "Est. N kcal", macro line, allergen
   line only when allergens are declared, "Generate new meal", "Replace meal
   from Discover") and the footnote; no save button.
2. "Generate new meal" shows "Generating…" on that card and disables every
   regeneration and replacement until it finishes; on success the meal is
   swapped and a success toast appears once.
3. A failed regeneration shows "Couldn’t generate a new meal. Try again.",
   keeps the meal, and re-enables the actions.
4. "Replace meal from Discover" opens `recipe-search` with that meal's
   `replaceMealId` and `isDraft=false`.
5. "Back" returns to the meal plan.
6. No overflow at 320×568, 390×844, 430×932 and text scale 1.0 / 1.3.
7. Accessibility: both card actions have labels that include the meal name;
   one combined label per card; "On your menu" is a header.

## Executable Proof

- [`test/features/edit_meal_plan_test.dart`](../../../test/features/edit_meal_plan_test.dart)
  covers cases 1–6.
- [`test/features/meal_plan_test.dart`](../../../test/features/meal_plan_test.dart)
  keeps the Bloc tests and checks that no save action remains.
- Case 7 and the other sizes are checked in review and the visual comparison.

## Update 2026-11-29 · owner UI review fixes

- Tapping a meal card opens its Recipe Details (`recipe-details?id=…`) on top
  of Edit Plan; Back returns to Edit Plan with the plan unchanged. Meals
  without a linked recipe are not tappable. Template meals now link to real
  catalog recipes only where the recipe is the same dish (chicken & quinoa
  bowl, lemon salmon & couscous, roasted chickpea crunch).
- The Weekly Meal Plan screen no longer exists.

Tests: `test/features/edit_meal_plan_test.dart`.
