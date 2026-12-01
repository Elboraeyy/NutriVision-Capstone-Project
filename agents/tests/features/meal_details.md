# Meal Details Test Plan

## Scope

Presentation alignment of `MealDetailsScreen` (route `meal-details`) with Figma
frame `206:6964` (see `docs/figma/meals/meal-details/design-notes.md`), plus a
duplicate-save and failure-feedback fix for scan review. Domain, data,
`MealsBloc`, routing and the Camera Scanner → Analyzing → Meal Details flow are
unchanged.

The screen has two modes:

- **Logged meal** (`id=<meal id>`, from Diary or Home): "Edit entry" and
  "Delete meal".
- **Scan review** (`mode=scan`, from Analyzing Meal): "Add to diary" and
  "Edit meal".

## Verification Cases

1. A logged meal shows the header (date · slot at time), photo, status chip,
   name and serving line, the Estimated nutrition card (kcal and macro tiles),
   the ingredients card with one row per food (amount and calculated macros),
   both footnotes, "Edit entry" and "Delete meal". No undo is promised.
2. A planned (not eaten) meal shows "Planned · Not in daily totals".
3. "Edit entry" starts `MealEditDraftStarted` for this meal and opens
   `meal-review?mode=edit`.
4. "Delete meal" asks for confirmation, deletes only this meal, shows the
   success toast and leaves the screen.
5. Scan review shows "AI scan review · Not yet in diary"; "Add to diary" saves
   the draft once and opens the meal-saved sheet; afterwards the button reads
   "Added to diary" (disabled) and the chip shows the eaten label.
6. While a scan save is in flight, "Add to diary" is disabled, so repeated taps
   cannot create duplicate entries.
7. Every failed scan save shows an `AppToast` error and re-enables "Add to
   diary"; the draft is kept and a retry on the same screen saves exactly one
   meal.
8. Scan "Edit meal" opens `MealScreen` review.
9. No overflow at 320×568, 390×844, 430×932 and text scale 1.3.
10. Accessibility: photo label, header semantics for the meal name and
    ingredients heading, one label per macro tile and ingredient row, enabled
    state on the primary button, delete conveyed by icon and text.

## Executable Proof

- [`test/features/meal_details_test.dart`](../../../test/features/meal_details_test.dart)
  covers cases 1–8. Case 6 holds the save open with a gated repository; with
  the guard removed the same test records 3 save attempts instead of 1.
- [`test/features/meals_and_recipes_test.dart`](../../../test/features/meals_and_recipes_test.dart)
  and [`test/features/full_figma_flow_test.dart`](../../../test/features/full_figma_flow_test.dart)
  keep covering standalone rendering, delete, and the Analyzing → Meal Details
  → saved-sheet journey.
- Cases 9 and 10 are checked in the visual comparison and review.

## Update 2026-11-29 · owner UI review fixes

- `mode=planned`: read-only view of a planned meal from Meal Plan
  ("Planned · Not in daily totals"), no Edit or Delete; without the planned
  meal it shows an unavailable message.

Tests: `test/features/planned_meal_details_test.dart`.


## Update 2026-11-30 · add-meal flow order (owner manual test, issue 6)

Owner reference: a screenshot of the four Figma frames side by side (Add
Manually → Edit Entry → Meal Details → Popup Confirmation). It supersedes the
cached frames for the buttons and the flow order:

- Add Manually primary action is **Edit entry**: it starts a manual draft
  (`MealManualDraftStarted` with the chosen meal/time, then
  `MealDraftFoodAdded` with the selected food and portion) and opens Make it
  your meal (`meal-review?mode=manual`). Nothing is saved here.
- Make it your meal (scan and manual) primary action is **Review meal
  details** (arrow icon): it validates the draft (at least one food, a
  portion above zero) and opens Meal details (`meal-details?mode=review`).
  Editing a diary meal keeps **Update meal**, which saves in place.
- Analyzing → "Continue to review" opens Make it your meal
  (`meal-review?mode=scan`) instead of Meal details.
- Meal details in review (`mode=review`, or `mode=scan`) shows the draft
  without the status chip, with **Confirm & save** (check) and **Delete
  meal**. Delete asks for confirmation, discards the draft, returns Home and
  shows an info toast; nothing reaches the diary. Confirm & save shows the
  "Meal saved to diary" sheet once.
- Owner decision: keep the extra controls not in the screenshot (portion
  card, "Show all results", "Create custom food", unit menu, portion
  warning card).
