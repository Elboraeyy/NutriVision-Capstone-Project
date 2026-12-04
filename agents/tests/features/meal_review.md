# Meal Review (Edit Entry) Test Plan

## Scope

Presentation alignment of `MealScreen` (route `meal-review`) with Figma frame
`206:7560` "Edit Entry" (see `docs/figma/meals/edit-entry/design-notes.md`),
plus a duplicate-save and failure-feedback fix for "Confirm & save". Domain,
data, `MealsBloc`, routing and the draft events are unchanged.

The screen header now reuses the shared `AppFlowHeader` (same height as Camera
Scanner and Analyzing Meal, which share the 177 Figma flow header). The primary
button reuses `AppPrimaryPillButton` from Meal Details (made public; no
behaviour change there).

The screen has three modes:

- **Scan** (`mode=scan`, from Meal Details scan "Edit meal"): "Make it your
  meal" / "AI results & review · Not yet in your diary".
- **Edit** (`mode=edit`, from Meal Details "Edit entry"): "Update your meal" /
  "Update meal"; saving keeps the meal id, shows a success toast and pops.
- **Manual** (no mode): empty draft, "Add a food".

## Verification Cases

1. Scan review shows the header, thumbnail (icon fallback; no local meal
   images), meal name field, occasion and time pills, "Foods & portions" with
   the Figma subtitle, one card per food (name field, remove, portion, unit),
   "Est. portion · check" on flagged foods, "Add a missed food", the yellow
   warning, the Estimated nutrition card, the Figma disclaimer, "Confirm &
   save" and the helper line. No item-count chip.
2. Food rows expose "Edit <food>" and "Remove <food>" labels; remove deletes
   that food from the draft.
3. "Add a missed food" opens `food-entry?mode=draft`.
4. Edit mode shows the update copy and saving replaces the same meal id.
5. While a save is in flight, "Confirm & save" is disabled, so repeated taps
   cannot create duplicate entries.
6. A failed save shows an `AppToast` error, re-enables the button and keeps the
   draft; a retry saves exactly one meal and opens the meal-saved sheet.
7. An empty draft blocks saving with an `AppToast` warning.
8. No overflow at 320×568, 390×844, 430×932 and text scale 1.0 / 1.3.
9. Accessibility: semantic labels on every field and pill, tooltip on remove,
   warning conveyed by icon and text, header semantics on "Foods & portions",
   one label per macro tile, disabled state on the primary button.

## Executable Proof

- [`test/features/meal_review_test.dart`](../../../test/features/meal_review_test.dart)
  covers cases 1–7. Case 5 holds the save open with a gated repository; with
  the guard removed the test no longer passes (the extra save never settles).
- [`test/features/meals_and_recipes_test.dart`](../../../test/features/meals_and_recipes_test.dart)
  and [`test/features/meal_details_test.dart`](../../../test/features/meal_details_test.dart)
  keep covering standalone rendering and the Meal Details → review entry.
- Cases 8 and 9 are checked in the visual comparison and review.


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

## Update 2026-11-30 · missed food and rename dialogs (owner manual test)

- Issue 1: "Add a missed food" opened a copy of Add Manually ("Add food to
  meal" with a "Meals" tab), so it read as adding another meal.
  Change (owner choice): it opens a small "Add a missed food" dialog
  (Ingredient + Amount (g), inline validation) and adds the ingredient as a
  new row in Foods & portions on the same screen (`MealDraftFoodAdded`).
  Known names take their macros from the food database through the bloc's
  existing lookup; unknown names keep the default per-100 g estimate.
  The `food-entry?mode=draft` route variant is no longer opened from the app.
- Issue 2: renaming the meal or a food, then Cancel, threw "A
  TextEditingController was used after being disposed": the controller was
  disposed as soon as `showDialog` returned, while the dialog was still
  animating out. Change: the meal name, food name and portion prompts use
  `showMealTextPrompt` (`widgets/meal_prompt_dialogs.dart`), whose dialog
  state owns and disposes its controller.
- Tests (`test/features/meal_review_test.dart`): missed food added in place
  with database macros; missed food validation and Cancel; meal name and
  food name edit + Cancel with no exception and unchanged values; food
  rename + Save. The old pattern was checked to reproduce the error.

## Food names with a capital (owner request, 2026-12-03)

Food names from a scan, added by hand, or renamed start with a capital
letter (`capitalizeFirst`: "penne pasta" → "Penne pasta"), like recipe
ingredients; a scanned meal's name too. Meals saved earlier keep their
names. Test: `test/features/food_name_case_test.dart` (failed first: lower
case); `typed_food_check_test.dart` now expects "Koshary".

## Confirm on Make it your meal (owner request, 2026-12-03)

"Review meal details" is now **Confirm** (check icon) for new meals, scanned
or manual: it saves the draft at once (`MealDraftConfirmed`) and the "Meal
saved to diary" popup follows; Meal details is no longer a step. The popup
returns true when "View in diary" or "Return home" is chosen; closed any other
way, the screen goes Home instead of leaving an empty form. Editing a diary
meal still says "Update meal". An empty draft or a zero portion shows the same
warnings as before.

Executable tests: `test/features/meal_review_test.dart` (Confirm saves once
and shows the popup; the warnings), `meal_details_test.dart` (scan flow saves
one meal; closing the popup returns Home), and the scan and Figma flow tests
(all failed first: the button said "Review meal details").

### Meal stays behind Meal saved (owner report, 2026-12-04)

After Confirm the bloc clears its draft, so the form behind the Meal saved
popup showed "No foods added yet". The screen now keeps the confirmed meal on
screen, read-only (Confirm disabled), with the subtitle "Saved to your diary".
Test: `meal_review_test.dart` "the confirmed meal stays behind the Meal saved
popup" (failed first: "No foods added yet" was shown).
