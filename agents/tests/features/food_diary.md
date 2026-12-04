# Food Diary Test Plan

## Scope

Presentation alignment of `FoodDiaryScreen` (route `food-diary`) with Figma
frame `206:7319` "View In diary" (see
`docs/figma/meals/view-in-diary/design-notes.md`). Domain, data, `MealsBloc`,
`HomeBloc` and routing are unchanged. New presentation code:
`meals/presentation/widgets/food_diary_widgets.dart`; `AppFlowHeader` gained
an optional `bodyHeight` (default unchanged).

Shared widgets moved to `lib/core/widgets/` (owner decision, 2026-12-01),
because other features used them from the meals feature. Behavior and
layout are unchanged; only the names and locations changed:

| Before (meals) | Now (core) | Also used by |
| --- | --- | --- |
| `MealFlowHeader` (`meal_flow_header.dart`) | `AppFlowHeader` (`app_flow_header.dart`) | meal_plan, profile, ai_assistant |
| `DiaryDateSwitcher` | `AppDateSwitcher` (`app_date_switcher.dart`) | meal_plan |
| `DiaryAiSuggestionCard` | `AppMealSuggestionCard` (`app_meal_suggestion_card.dart`) | ai_assistant |
| `DiaryFoodImage` | `AppFoodImage` (`app_food_image.dart`) | used by the two above |
| `MealPrimaryPillButton` (`meal_details_widgets.dart`) | `AppPrimaryPillButton` (`app_primary_pill_button.dart`) | meal_plan |

No feature imports another feature's presentation widgets for these any
more. The one remaining case is intended: `showMealSavedConfirmation`
(`meals/presentation/widgets/meal_saved_sheet.dart`), opened by Home and AI
Conversation after they log a meal, stays in the meals feature because it
reads `MealsBloc`, `OnboardingBloc`, and the `LoggedMeal` entity, and
`lib/core/` must not depend on features. Existing widget tests (food diary, AI conversation, meal plan, full
flow) cover them unchanged apart from the names.

## Owner decisions applied (2026-11-29)

- The header "Scan meal" button and the old per-section "Add food" buttons are
  removed. Every slot keeps a working add path: an "Add food" action beside
  each section title, and the empty-slot message is also tappable. Both open
  `food-entry` with the slot's category and the selected day.
- The suggestion card has no refresh button (Home has none and there is no
  refresh event).
- The calorie ring matches Home (progress arc on the track).

## Verification Cases

1. The screen shows "Your food diary", the date switcher with "Today", the
   Daily intake card ("Logged food only"), the four sections, logged meal cards
   ("Est. … kcal", macro line) and the footnote with the eaten-entry count.
   No "Scan meal" action.
2. Previous/next day changes the date label, the listed meals and the totals;
   "Today" shows only on today.
3. Tapping a meal card dispatches `MealSelected` and opens `meal-details` for
   that meal.
4. Each of Breakfast, Lunch, Dinner and Snacks opens `food-entry` with
   `mode=log`, its category (`Snack` for Snacks) and the selected date,
   including a past date.
5. Tapping an empty-slot message opens `food-entry` for that slot and day.
6. The AI suggestion appears only when the selected day is today, under the
   slot its tag names ("For breakfast/lunch/dinner", "Smart snack"), and only
   while that slot has no entry. It never appears on other days.
7. "Add to diary" saves one entry with a stable id
   `diary-suggestion-<yyyy-MM-dd>-<slot>`, in that slot, dated the selected day
   (today). The action is disabled while saving and the card disappears once
   the slot has an entry, so repeated taps cannot add duplicates; a repeated
   save with the same id updates the same entry (repository upsert).
8. A successful add opens the existing "Meal saved to diary" sheet (no extra
   toast). Every failed save shows an `AppToast` error and re-enables the
   action, including consecutive failures (the bloc stays in `failure`, so the
   screen compares against the state captured when the save started rather
   than waiting for a status change). The user can retry on the same date
   without leaving the screen.
9. No overflow at 320×568, 390×844, 430×932 and text scale 1.3.
10. Accessibility: date buttons labelled "Previous day"/"Next day" with 48 px
    targets; each "Add food to <slot>" action, meal card and empty slot is one
    labelled button; section titles are headers; card colour is decorative.

## Executable Proof

- [`test/features/food_diary_test.dart`](../../../test/features/food_diary_test.dart)
  covers cases 1–8. The case 8 regression test uses a repository that fails
  twice, checks the error and the enabled action after each failure, then
  checks that the third attempt saves exactly one dinner for today.
- [`test/features/full_figma_flow_test.dart`](../../../test/features/full_figma_flow_test.dart)
  covers the saved sheet's "View in diary" → diary navigation.
- Cases 9 and 10 are checked in review and the visual comparison.

## Swipe to delete (owner request, 2026-12-03)

A meal card in the Food Diary can be swiped left (red "Delete" background) to
remove the meal from the diary. The card leaves the list at once; a success
toast says "Removed "<meal>" from your diary." with **Undo**
(`MealDeleteUndoRequested` saves it back) for 5 seconds; a failed delete
brings the card back with "Couldn’t remove this meal. Try again.". Screen
readers get a "Delete" custom action on the card. `AppToast` gained an
optional action button (`actionLabel`, `onAction`) for this.

Executable tests: `test/features/food_diary_test.dart`, group swipe to delete
(swipe deletes and Undo restores; the card offers a screen-reader action;
both failed first).

## Meals tab: Plan | Diary (owner request, 2026-12-03)

The Diary was reachable only from a small Home link and looked like the Meal
Plan, so users could not tell them apart. The "Meal Plan" tab is now
**Meals**, with a **Plan | Diary** switch (`AppSegmentedTabs`) at the top of
both screens, one tap apart and on the same day:

- Plan: the meal plan as before (Generate plan, Edit plan, Copy this day).
  Caption: "What you plan to eat. Tick a meal when you eat it, and it is added
  to your Diary."
- Diary: everything eaten from any source. Caption: "Everything you ate:
  scans, added food, and ticked plan meals." It now has the tab header and the
  navigation bar (Meals selected) instead of a back button, and its route uses
  the tab transition.
- Home: "Recently logged" is "Today’s diary"; its Diary link and a tap on the
  full nutrition card open the Diary.

No data, storage, or Firestore change.

Executable tests: `test/features/meals_tab_test.dart` (the tab is Meals; Plan
and Diary switch both ways with the right selection; switching keeps the day;
Home opens the Diary from its card and link; all failed first). Local
renders: `build/visual_review/meals/plan.png`, `diary.png`, `home.png`.

### Swipe shape (owner report, 2026-12-03)

The swiping card and its red background had different corners (one square,
one rounded). The `Dismissible` is now inside one `ClipRRect` with the card's
radius (`DiaryMealCard.borderRadius`), and the background has no radius of its
own. Test: the card and its background share one rounded clip (failed
first: no clip).

### Separate delete pill (owner report, 2026-12-04)

The shared clip still showed red in the card's rounded corners while swiping.
`DiarySwipeToDelete` now keeps the card's own shape and draws the red
"Delete" as its own rounded pill on the right, growing with the swipe with an
8 px gap. Test: "the red delete pill is separate from the swiping card"
(failed first: the red started at the card's left edge).

## Meal type from the meal order (owner decision, 2026-12-04)

The meal type of a new entry no longer comes from the clock, because people
sleep at different hours. `MealSlotResolver` (meals domain) starts the
user's eating day after the last gap of 6 hours or more without eating
(sleep): its first meal is Breakfast, then Lunch, then Dinner, then Snacks
(snacks do not move the order on; a skipped meal does not come back). With
nothing ever logged, the clock decides. It is used for new, scanned and
manual entries (MealsBloc, Add food, Review), Home's suggestion and "Add to
diary", the chat's meal slot and "Add to diary", and Progress tips. The user
can still change the type. Tests: `meal_slot_resolver_test.dart` (rule cases
and MealsBloc: breakfast an hour ago gives Lunch at any hour, which failed
with the clock rule at 6:30 PM), and the suggestion case in
`food_diary_test.dart`.
