# Meal Saved Sheet (Popup Confirmation) Test Plan

## Scope

Presentation alignment of `showMealSavedConfirmation`
(`meals/presentation/widgets/meal_saved_sheet.dart`) with Figma frame
`206:7452` "Popup Confirmation" (see
`docs/figma/meals/popup-confirmation/design-notes.md`). The totals logic, the
function signature, the callers, routing, domain and data are unchanged.

The sheet is shared by five callers: Edit Entry (`MealScreen`), Meal Details
scan review, Add Food, Food Diary, and Home "Log suggestion". "View in diary"
reuses `MealPrimaryPillButton`.

## Verification Cases

1. The sheet shows the lime check, "Meal saved to diary", the date · slot ·
   time line, the meal card (thumbnail with icon fallback, name, kcal and
   macros), the dark "Today's diary updated" card (remaining kcal, total,
   P/C/F chips, progress bar), the status line, "View in diary", "Return Home"
   and the footnote.
2. Today's totals include every eaten meal of today plus the saved meal once;
   planned (not eaten) meals are excluded; remaining = goal − total, never
   below zero.
3. "View in diary" closes the sheet and opens `food-diary`.
4. "Return Home" closes the sheet and opens `/home`.
5. On 320×568 with text scale 1.3 the chips wrap under the total and the sheet
   scrolls; nothing overflows and every action stays reachable.
6. Accessibility: the title is a header and a live region (announced when the
   sheet opens); the meal card and the totals card each have one combined
   label; buttons are 52 high; the status line uses an icon and text.

## Executable Proof

- [`test/features/meal_saved_sheet_test.dart`](../../../test/features/meal_saved_sheet_test.dart)
  covers cases 1–6.
- [`test/features/meal_review_test.dart`](../../../test/features/meal_review_test.dart),
  [`test/features/meal_details_test.dart`](../../../test/features/meal_details_test.dart),
  [`test/features/food_diary_test.dart`](../../../test/features/food_diary_test.dart)
  and [`test/features/full_figma_flow_test.dart`](../../../test/features/full_figma_flow_test.dart)
  keep covering the sheet opening from each save flow.
- Layout at 320×568, 390×844 and 430×932 (text scale 1.0 / 1.3) is checked in
  the visual comparison.

## Known Limitation (not changed)

Home "Log suggestion" opens the sheet right after dispatching
`MealSaveRequested`, before the save result is known. The other callers open it
only after a successful save.
