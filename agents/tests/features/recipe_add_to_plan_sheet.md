# Add to Meal Plan Sheet Test Plan

## Scope

Presentation and feedback alignment of the "Add to Meal Plan" bottom sheet
opened from Recipe Details, with Figma frame `206:8301` "Popup Confirmation
2" (see `docs/figma/recommendations/popup-confirmation-2/design-notes.md`).
Routes, domain, data and dependencies are unchanged.

Changes:

- New `recommendations/presentation/widgets/recipe_add_to_plan_sheet.dart`:
  `showRecipeAddToPlanSheet`, `RecipeAddToPlanSheet`, `recipePlanSlots`.
  The old inline sheet, `_slotTime`, `_tileHex` and `_SheetMacroChip` were
  removed from `recipe_details_widgets.dart`; `RecipeActionSection` calls the
  new function.
- Layout per Figma: cream sheet (top radius 32, 40% black scrim, handle);
  recipe card (photo 96×130, title, "25 min · Easy", chips "420 kcal" /
  "30 g P" / "48 g C" (yellow) / "12 g F" (peach)); "Lunch ⌄" meal picker and
  "Today · 12:30 PM ✎" day picker; `AppActionButton` "Add to Meal Plan";
  outline "Cancel – back to recipe"; helper.
- Feedback: the sheet now waits for `MealPlanBloc` to finish the save. On
  success it shows `AppToast.success` ("Added … to Dinner · Tomorrow.") and
  closes; on failure (or a 10 s timeout) it shows `AppToast.error` and stays
  open for a retry. Previously it closed and reported success before saving.
- `MealPlanBloc` add-meal failure text is user-safe ("Couldn’t add the recipe
  to your plan. Try again.") instead of the exception.

Decisions (2026-11-29):

- En dash in "Cancel – back to recipe" (Figma uses a hyphen; open question).
- The time follows the chosen meal (Breakfast 8:00 AM, Lunch 12:30 PM, Dinner
  7:00 PM, Snack 4:00 PM); the ✎ picker chooses the day (Today, Tomorrow, the
  day after), as the old sheet allowed.
- The old "Profile restrictions" card is gone; a peach warning appears only
  when the recipe contains a saved allergy.

## Verification Cases

1. The sheet shows the recipe card with meta and macro chips, "Lunch" (the
   recipe's first slot) and "Today · 12:30 PM", both actions and the helper;
   no allergy warning without saved allergies.
2. The pickers change the slot ("Dinner" → "Today · 7:00 PM") and the day
   ("Tomorrow · 7:00 PM").
3. Adding saves to the chosen day and slot, confirms with a toast and closes.
4. A failed save keeps the sheet open, shows the error (no exception text)
   and re-enables the button.
5. "Cancel" closes without adding anything.
6. A recipe with a saved allergen shows the warning.
7. No overflow at 320×568, 390×844, 430×932 and text scale 1.0 / 1.3.
8. Accessibility: the card is announced as "Add … to your meal plan" with its
   macros; pickers are labelled buttons ("Meal, Lunch", "Day, Today at
   12:30 PM").

## Executable Proof

- [`test/features/recipe_add_to_plan_sheet_test.dart`](../../../test/features/recipe_add_to_plan_sheet_test.dart)
  covers cases 1–7.
- [`test/features/recipe_details_screen_test.dart`](../../../test/features/recipe_details_screen_test.dart)
  opens the sheet from Recipe Details.
- Visual comparison: local renders in
  `build/visual_review/recommendations/popup-confirmation-2/after/`.
