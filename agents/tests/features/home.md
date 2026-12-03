# Home Feature Test Plan

## Acceptance matrix

- [ ] Dashboard loading renders a non-blocking loading state.
- [x] Successful dashboard data renders the nutrition card and sections.
- [ ] Repository failure renders a recoverable error state.
- [ ] Tab selection updates the active tab without duplicating dashboard data.
- [x] Floating header and bottom navigation preserve the established layout.
- [ ] Unavailable actions communicate clearly without noisy toasts.
- [x] Numbers use thousands separators (calories, water).
- [x] The system text size is respected and capped at 1.3; the fixed header and
      navigation bar cap at 1.15.
- [x] The active navigation tab is exposed as a selected button to assistive
      technology.

## Figma fidelity (frame 206:7848)

Reference: `docs/figma/home/home/` (design notes and `reference.png`).

- [x] Colors use `AppColors` tokens, including `surfaceGreen` and `trackGreen`.
- [x] Sizes and type follow the design notes through `AppResponsive`.
- [x] Macro tiles show progress bars; the meal and suggestion cards show photos
      with an icon fallback.
- [x] Local renders at 320×568, 390×844, 430×932, 390×1103 and text scale 1.3
      were compared under `build/visual_review/home/home/` (not committed).
- [ ] Refresh-suggestion button: deferred until its behaviour is defined.
- [ ] Light / ExtraBold font weights: deferred; the nearest bundled weights are
      used.

## Required executable coverage

- [x] Existing dashboard state test: `test/features/home_cubit_test.dart`.
- [x] Widget tests for sections, empty meal state, number formatting, text
      scaling, navigation semantics and quick add water:
      `test/features/home_screen_test.dart`.
- [x] Home → manual log flow: `test/features/full_figma_flow_test.dart`.
- [ ] Repository success/failure tests.
- [ ] Bloc event tests for loading and tab selection.
- [ ] Widget tests for loading and error states.
- [ ] Integration test for authenticated navigation into home.

## Get started card (2026-12-02)

A user who has never logged a meal sees "New here? Start with these" below the
empty "Recently logged" card: log a first meal (opens the scanner), plan the
meals (Meal Plan tab), ask the AI assistant (opens the chat). It disappears by
itself after the first logged meal; nothing is stored. `HomeDashboard.hasLoggedMeals`
(true by default) carries the state. Tests: `test/features/home_screen_test.dart`
("Get started card").

## Collapsing nutrition card (owner request, 2026-12-03)

The floating "Today’s nutrition" card shrinks when the user scrolls down and
stays at the top as a compact bar (76 high at the 390 reference): a small
calorie ring, consumed calories in the progress text colour, remaining or
over goal, and P/C/F grams with small bars coloured by progress. It collapses
past 48 px of scroll and expands again under 16 px (no flicker at the edge),
with a 260 ms height and cross-fade animation (instant when the system turns
animations off). Tapping the compact bar scrolls back to the top, where the
full card returns. Each layout is drawn at its own height and clipped, so
neither overflows during the animation. Screen readers hear one label with
every value and "Double tap to show the full card".

State: the collapsed flag is local presentation state in `_HomeLayout`
(scroll controller listener), not a Bloc.

Executable tests: `test/features/home_screen_test.dart`, group collapsing
nutrition card (collapse and restore, tap to top, no overflow at 320/390/430
and text scale 1.0/1.3; all failed first: there was no compact card).
Local renders: `build/visual_review/home/full.png` and `compact.png`.

## New day refresh (audit, 2026-12-03)

Home totals and water loaded once and then followed data changes, so they kept
showing yesterday after midnight or when the app came back the next day.
`DayChangeWatcher` (`lib/app/day_change_watcher.dart`, in the app builder)
checks the calendar day when the app returns to the foreground and at midnight
while it stays open, and on a new day asks `HomeBloc` for the dashboard and
`WaterBloc` for today's water.

Executable tests: `test/features/day_change_watcher_test.dart` (back on
another day refreshes, same day does not, midnight while open refreshes and
reschedules, the app includes the watcher; failed first: no watcher).
