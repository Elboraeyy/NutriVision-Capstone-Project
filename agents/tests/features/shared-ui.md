# Shared UI Test Plan

## Acceptance matrix

- [ ] Theme tokens render consistently across features.
- [ ] Responsive helpers work at narrow, normal, and wide widths.
- [ ] Overlay scaffold preserves transparent header space and scroll behavior.
- [ ] Shared buttons and fields expose meaningful labels and tap targets.
- [ ] AppToast renders success, error, warning, and info variants correctly.
- [ ] No feature creates a duplicate of an existing shared control.

## Required executable coverage

- [ ] Widget tests for each shared control changed.
- [ ] Responsive widget tests for changed layout constraints.
- [ ] Accessibility/semantics checks for important controls.
- [ ] Visual/manual review against the NutriVision design language.

## Progress colours by goal (2026-12-03)

Owner request: bars and rings show how close the day is to its goal.
`AppProgressColors.of(value, target, base:)` in `lib/core/theme/` returns the
screen's usual colour under 60 %, amber from 60 %, orange from 85 % up to the
goal, and red over it. Used by the Home calorie ring and macro tiles, the
Food diary macro tiles, the Progress nutrient bars, the planned / draft daily
totals, and the meal saved sheet. Water follows the same colours since
2026-12-03 (owner request; it kept its own colour before). The value and goal stay written next to every bar, so
colour is never the only sign.

Executable tests: `test/features/progress_colors_test.dart` (thresholds, and
the draft daily totals from the owner's screenshot: protein 91/155 base,
carbs 260/207 red, fat 49/69 amber).

### Home ring number (owner request, 2026-12-03)

The calories number inside the Home ring follows the ring's step through
`AppProgressColors.textOf`: green, then darker amber, orange, and red shades
(`amberText`, `orangeText`, `overText`) that keep at least 4.5:1 contrast on
the cream and surface-green cards (the ring colours themselves are 2.5–3.9:1,
too light for text). "kcal consumed" stays muted green.

Executable tests: `test/features/progress_colors_test.dart` (steps and
contrast) and `test/features/home_screen_test.dart` (the number turns red
over the goal; failed first: it stayed green).

## Calendar-day arithmetic (audit, 2026-12-03)

Day stepping used 24-hour `Duration`s, which is wrong on daylight-saving days.
Egypt changes the clock at midnight: 24 hours before Apr 25, 2026 is Apr 23
(the meal plan's previous day skipped Apr 24 and Progress showed a day twice),
and 24 hours after Oct 29, 2026 is still Oct 29 ("Tomorrow" in Add to plan was
today). `CalendarDays` (`lib/core/utils/calendar_days.dart`) steps the day
number instead; Progress, Insights, the meal plan date switcher, Add to plan,
and the assistant's "Yesterday" use it.

Executable tests: `test/core/calendar_days_test.dart` (calendar stepping, and
a guard that no code in `lib/` steps days by 24-hour durations; failed first
with every site listed). Daylight saving itself cannot be simulated in a test
on every machine, so the guard keeps the rule.

### Diary ring (owner report, 2026-12-03)

The Food Diary "Daily intake" ring and its calories number stayed green over
the goal. They now follow `AppProgressColors` like Home: the ring uses `of`
and the number `textOf`. Test: `test/features/progress_colors_test.dart`
(2,247 of 2,000 kcal is red; failed first: green).

### Tapping the current tab (owner request, 2026-12-03)

Tapping the tab already shown in `AppFloatingNavigationBar` did nothing. It
now returns the page to the top: by default the bar animates every scroll
view on the route's `PrimaryScrollController` to 0 (vertical scroll views
without their own controller use it on phones), instantly when the system
turns animations off. Home, which has its own controller, passes
`onReselected` and also expands its nutrition card.

Executable tests: `test/features/nav_reselect_test.dart` (Home, Meal Plan,
Discover, Progress, and Profile return to the top; all failed first: the
pages stayed scrolled).

### Water (owner request, 2026-12-03)

The Home water card (bars and "x / y ml") and the Water tracker card (bars and
the big consumed number) now follow `AppProgressColors` like calories: bars
use `of`, numbers `textOf`. At the goal they are orange and over it red, as
the owner chose after being told that reaching the water goal is good.

Executable tests: `test/features/progress_colors_test.dart` (3,000 of 3,000
ml is orange) and `test/features/home_screen_test.dart` (over the goal is
red); both failed first: green.

### Names with capitals (owner request, 2026-12-03)

A name typed in lower case ("ahmed") showed as typed in the Home greeting.
`displayName` (`lib/core/utils/display_name.dart`) trims it and capitalizes
the first letter of each word for display on Home and the Profile card; the
stored name is unchanged. Test: `test/core/display_name_test.dart` (failed
first: no helper).

### What is left (owner request, 2026-12-03)

The macro tiles showed "120 / 200 g" and the user had to subtract. Under each
Home and Diary macro tile a line now says "80 g left", "Goal reached", or
"25 g over" (`amountLeftLabel`, `lib/core/utils/amount_left.dart`); screen
readers hear it too. Progress rows already said "… remaining" and now say
"… over" past the target instead of "0 g".

Executable tests: `test/core/amount_left_test.dart`, `progress_colors_test.dart`
(the Diary tiles), and `home_screen_test.dart` (three "… g left" lines); the
widget tests failed first. A local sweep found no overflow on Home, Diary,
and Progress at 320 and 390 wide with text scale 1.0 and 1.3.
