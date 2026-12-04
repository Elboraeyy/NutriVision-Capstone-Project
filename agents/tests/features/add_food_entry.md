# Add Food Entry (Add Manually) Test Plan

## Scope

Presentation alignment of `AddFoodEntryScreen` (route `food-entry`) with Figma
frame `206:7112` "Add Manually" (see
`docs/figma/meals/add-manually/design-notes.md`), plus two save fixes in log
mode. Sections moved to `presentation/widgets/add_food_entry_widgets.dart`;
the header reuses `AppFlowHeader` and the primary action reuses
`AppPrimaryPillButton`. Domain, data, `MealsBloc`, routing and callers are
unchanged.

**Repaired on 2026-12-01 (owner approval):** the screen no longer reads
`NutritionRepository` (was deferred violation #1 in
`agents/skills/architecture-audit-refactor.md`). Search results and
favorites come from `FoodCatalogBloc` (nutrition feature, registered in
`lib/app/app.dart`) through `SearchFoods`, `GetFavoriteFoods`, and
`ToggleFavoriteFood`. Stars update while the screen is open, including
stars changed on another device (`NutritionRepository.favoriteFoodsChanges`).
Layout and texts are unchanged. Tests: the existing
`test/features/add_food_entry_test.dart` cases (the harness now provides
`FoodCatalogBloc`) plus "a star added on another device shows while the
screen is open", and `test/features/favorite_foods_live_test.dart`
(repository announcements and `FoodCatalogBloc`; against a repository that
never announces, the four live cases fail).

Manual check (two devices, same account): a star added on one device shows
on the other while Add Food is open. Passed, as reported by the owner on
2026-12-01.

Modes: superseded on 2026-11-30. The screen has one mode (Home "+", Diary
meal slots): "Home" / "Your food entry"; "Edit entry" starts a manual draft
and opens Make it your meal (see the update below). The former **draft** mode
("Add food to meal", opened by "Add a missed food") was removed; missed foods
are now added in place on Make it your meal.

Owner decisions (2026-11-29): keep the labels "Save entry to diary" / "Add to
meal review" (Figma shows "Edit entry"); keep the portion card and "Create
custom food" (not in Figma), restyled to the design.

## Verification Cases

1. Log mode shows the header, "Find your food", search, Meals | Favorites,
   the per-100 g caption, result rows with category · kcal · protein per
   100 g, the portion card, the date, Meal and Time eaten fields, the primary
   action and the footnote.
2. Dropdown values use the app font.
3. Selecting another result updates the portion card.
4. Starring a food shows it under Favorites; un-starring empties the list.
5. Two saves in one visit create two diary entries (each save gets its own
   id; previously the second save replaced the first).
6. While a save is in flight the action is disabled and the success sheet is
   not shown yet; repeated taps save once.
7. A failed save shows an `AppToast` error and no success sheet; a retry saves
   exactly once and opens the sheet.
8. Draft mode adds the food to the draft, does not save to the diary, and
   goes back.
9. More than five results collapse behind "Show all N results" (no nested
   scroll area).
10. No overflow at 320×568, 390×844, 430×932 and text scale 1.0 / 1.3.
11. Accessibility: header semantics on "Find your food"; result rows expose
    name, per-100 g values and selected state; favourite buttons have
    tooltips; tabs expose selected state; selection shown by fill, outline
    and ✓ (not colour alone); field labels are announced.

## Executable Proof

- [`test/features/add_food_entry_test.dart`](../../../test/features/add_food_entry_test.dart)
  covers cases 1–9. With the old id formula, case 5 fails (1 meal instead of
  2).
- [`test/features/food_diary_test.dart`](../../../test/features/food_diary_test.dart)
  keeps covering the Diary slot → food entry parameters.
- Cases 10 and 11 are checked in the visual comparison and review.

## Update 2026-11-29 · owner UI review fixes

Supersedes item 9 above.

- Three results show inline; "Show all N results" opens the separate
  `FoodSearchResultsScreen` (`food-search-results`) with the same results.
  Picking a food there returns it as the selected food (kept visible in the
  short list); stars toggled there show in Favorites.
- "Create custom food" appears only in Meals (also in the no-match state),
  never in Favorites. Favorites has its own caption and empty state.
- The custom food dialog uses the Add Manually field style and validates the
  name and non-negative values inline.

Tests: `test/features/add_food_entry_test.dart` (results screen, selection
return, Back, favourites from the results screen, Favorites without custom
food, dialog validation, no overflow at 320/390/430 × 1.0/1.3).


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

## Confirm next to Edit entry (owner request, 2026-12-03)

The action row now holds two buttons: a light **Edit entry** (unchanged: it
starts a manual draft and opens Make it your meal) and the main **Confirm**
(green pill, lime check). Confirm saves the selected food at the entered
portion, meal, and time straight to the diary through the same draft save as
Meal details (`MealManualDraftStarted`, `MealDraftFoodAdded`,
`MealDraftConfirmed`), then shows the "Meal saved to diary" sheet. It is
disabled while saving, so a double tap logs the food once; a failed save shows
"Couldn’t save this food. Try again." and stays on the screen. No food or an
amount of 0 shows the same warnings as Edit entry.

Executable tests: `test/features/add_food_entry_test.dart`, group Confirm
(saved once and the sheet shown, a failed save retried, the amount check; all
failed first: there was no Confirm button).

## Eaten before (audit improvement, 2026-12-03)

A third source tab, **Eaten before**, lists meals logged before (the recent
35-day window), each name once, newest first, at most 10. Each row shows the
meal, its category, calories, and protein, and a "+" ("Log <meal> again")
that logs it again at once with the meal and time chosen below
(`MealLogAgainRequested`: a new entry with the same foods and stored totals;
the original stays). The "Meal saved to diary" sheet follows; a failed save
shows "Couldn’t log this meal. Try again." Saving actions are disabled while a
save runs. Typing in the search returns to Meals. With no past meals the tab
says "Meals you log show here, so you can log them again."

Executable tests: `test/features/add_food_entry_test.dart`, group Eaten
before (the bloc saves a copy at the new meal and time; the list is deduped,
newest first, and logs again; the empty text; all failed first: no event and
no tab).
