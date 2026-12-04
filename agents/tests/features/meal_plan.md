# Meal Plan Tab Test Plan

## Scope

Presentation alignment of `MealPlanScreen` (route `meal-plan`) with Figma
frame `206:5249` "Meal Plan" (see
`docs/figma/meal_plan/meal-plan/design-notes.md`), plus a feedback fix for
"Log meal". `MealPlanBloc`, domain, data, routes and dependencies are
unchanged.

Layout: left-aligned tab header (`MealPlanTabHeader`) and one scrolling body
(date switcher, "Generate plan", Planned nutrition card, day header, meal
rows, weekly link) under the floating navigation. The nutrition card no longer
floats over the header.

Shared widget change: `PlannedNutritionCard` was restyled to the Figma card,
so Edit Meal Plan, Weekly Meal Plan and AI Plan Generate show the same card.
`PlannedMealCard` and `MealSubHeader` are unchanged. `AppDateSwitcher` and
`AppPrimaryPillButton` are reused from the meals feature.

Owner decisions (2026-11-29): the day list follows the selected date (Figma
shows Oct 14 in the switcher but Oct 15 in the list); keep "Log meal" on each
row and a compact "Weekly Meal Plan" link (not in Figma); remove the tips
banner, macro line and allergen badge from these rows.

## Verification Cases

1. The tab shows "NutriVision", "Your week, well planned.", the subtitle, the
   date switcher with "Today", "Generate plan", the Planned nutrition card
   (kcal / target, three macro tiles with bars, the estimate note), the day
   header with "Edit plan", the planned/logged summary, meal rows (slot ·
   time, name, "Est. N kcal", "Log meal") and the weekly link.
2. The date switcher and the day header always show the same date; the arrows
   change the day.
3. A day without meals shows "No meals planned for this day".
4. "Generate plan", "Edit plan", a meal row and "Weekly Meal Plan" open their
   routes.
5. "Log meal" reports success only after the save succeeds; while it is in
   flight the actions are disabled and repeated taps save once.
6. A failed "Log meal" shows an `AppToast` error, no success, and allows a
   retry that saves once.
7. `MealPlanBloc` toasts fire once per new message (no repeats on unrelated
   state changes).
8. No overflow at 320×568, 390×844, 430×932 and text scale 1.0 / 1.3; the
   header scales its text block down instead of clipping.
9. Accessibility: header semantics on the title, card and day title; one
   label per macro tile and per meal row; labelled "Log <meal> to diary"
   actions; date arrows labelled "Previous day" / "Next day".

## Executable Proof

- [`test/features/meal_plan_screen_test.dart`](../../../test/features/meal_plan_screen_test.dart)
  covers cases 1–6.
- [`test/features/meal_plan_test.dart`](../../../test/features/meal_plan_test.dart)
  keeps covering the Bloc and the other meal plan screens.
- [`test/features/full_figma_flow_test.dart`](../../../test/features/full_figma_flow_test.dart)
  covers Meal Plan → Weekly Meal Plan → AI Plan Generate.
- Cases 7–9 are checked in review and the visual comparison.

## Update 2026-11-29 · owner UI review fixes

Supersedes the "Log meal", meal-row and weekly-link items above.

- The "Log meal" pill is replaced by a check action (since 2026-12-03 it
  is drawn like the chosen goal: an empty circle, then a lime ring and
  check on the row, which turns dark green; every row shares one colour;
  `test/features/meal_plan_row_style_test.dart`; 48 px target; "Mark X as eaten" /
  "X logged as eaten"; tap action exposed to screen readers; no undo).
- Tapping the date in the switcher opens a calendar (`showMealPlanDatePicker`,
  ±1 year) and dispatches `MealPlanDateChanged`; Cancel keeps the day.
- A meal row opens Meal Details: a logged meal opens its diary entry
  (`meal-details?id=…`); an unlogged one opens the read-only planned view
  (`meal-details?mode=planned`, `LoggedMeal` preview passed as `extra`).
- The "Weekly Meal Plan" link, `WeeklyMealPlanScreen`, the
  `weekly-meal-plan` route and the bloc week state (`MealPlanWeekRequested`,
  `weekPlans`, `activeWeekStart`, `isLoadingWeek`) were removed after
  checking they had no other entry point. 7-day generation stays in AI Plan
  Generate.
- Planned meal ids are scoped to date and slot (`m1_alt1@2026-06-01#0`), and
  `replaceMeal(date, id, meal)` changes only that meal on that day.

Tests: `test/features/meal_plan_screen_test.dart` (check action, one-way,
calendar, Cancel, planned vs logged Meal Details) and
`test/features/meal_plan_test.dart` (unique ids, `replaceMeal` scope,
multi-day generation and approval, draft day selection).

## Update 2026-11-29 · check button toggles (owner manual test)

- Issue: the check was one-way; a logged meal's check could not be tapped.
- Change: tapping a logged meal's check removes the diary entry that marks
  it as eaten (`MealDeleteRequested`, entry found with the same matching
  rules as the plan's logged status: planned meal id, recipe, then name).
  The plan refreshes from the diary, so the check, logged count and totals
  update. All checks are disabled while a log or unlog is in flight.
  Feedback: info toast `Removed "<meal>" from your diary.`; error toast
  `Couldn’t update "<meal>". Try again.`. If no matching diary entry is
  loaded, an info toast points to Meal Diary.
- Semantics: always a button; logged label unchanged with the hint
  "Tap to mark as not eaten"; tooltip "Unmark".
- Note: a manual diary entry that matches by recipe or name is what marks
  the meal as logged, so unchecking removes that entry too.
- The planned-meal → `LoggedMeal` mapping moved unchanged to
  `presentation/widgets/planned_meal_preview.dart` so AI Plan Generate can
  reuse it.
- Tests (`test/features/meal_plan_screen_test.dart`): log → unlog → log
  again; checks disabled while an unlog is in flight.

## Plan vs Diary hint (2026-12-02)

Under "Generate plan" one line explains that the plan is what the user intends
to eat and that ticking a meal adds it to the Food Diary. Test:
`meal_plan_screen_test.dart` ("shows the Figma sections for today's plan").

## Copy this day (audit improvement, 2026-12-03)

A planned day has a "Copy this day" icon beside "Edit plan" (hidden when the
day is empty). It opens a sheet: Tomorrow, Next 3 days, Next 7 days. The
meals are planned on each target day, replacing what was there
(`CopyMealPlanDay` → `MealPlanRepository.copyDay`): ids are scoped to the new
day so logging one day never ticks another, and eaten checks are not copied.
Days are stepped by calendar day. A success toast says "Copied to tomorrow."
or "Copied to the next N days."; a failure says "Couldn’t copy this day. Try
again."

Executable tests: `test/features/copy_plan_day_test.dart` (copies keep the
meals with new unique ids and no checks; an empty day cannot be copied; the
bloc copies N days and confirms; the sheet copies to tomorrow; no icon on an
empty day; all failed first: no use case or button).
