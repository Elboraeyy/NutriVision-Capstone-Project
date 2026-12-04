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

## Pinned nutrition summary (owner requests, 2026-12-03 and 2026-12-04)

Home now scrolls like Progress (owner request, 2026-12-04, replacing the
2026-12-03 in-place collapse). The green header and the full "Today’s
nutrition" card move up with the page (the status bar strip stays green).
Past 240 px of scroll (unpinned again under 180 px, no flicker) a green
"Today" header and the compact card (70 high at the 390 reference: calorie
ring, consumed calories, remaining or over goal, P/C/F with small bars) slide
in from the top with the 240 ms fade-and-size animation shared with Progress
(`AppPinnedSummaryHeader` in `lib/core/widgets/`, instant when the system
turns animations off). A cream backdrop hides the page behind them. Tapping
the compact card scrolls back to the top. Screen readers hear one label with
every value and "Double tap to show the full card".

State: the pinned flag is local presentation state in `_HomeLayout` (scroll
controller listener), not a Bloc.

Executable tests: `test/features/home_screen_test.dart`, group pinned
nutrition summary (a short scroll moves the full card with the page; past it
the header, compact card and backdrop are pinned and scrolling back restores
the full card; tap to top; no overflow at 320/390/430 and text scale 1.0/1.3).
The first two failed first (the card collapsed in place, with no backdrop).
Local renders: `build/visual_review/b/home-0.png`, `home-130.png`,
`home-300.png`.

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

### Smooth return and soft edge (owner report, 2026-12-04)

Going back from the compact card to the full one had no animation (the full
card was not drawn while pinned and popped in), and the cream backdrop cut
the page off with a hard edge. The full card is now always drawn and keeps
moving with the page under the pinned header; the header slides down/up with
a fade (240 ms, ease-out/in) and reveals it. The backdrop is solid cream to
the middle of the card and fades to transparent 28 px below it. Floating
surfaces share one shadow, `AppShadows.floating` (navigation bar, Home
nutrition card, pinned card). Tests: the pinned group in
`home_screen_test.dart` and `progress_pinned_test.dart` (the full card under
the header and the fading backdrop both failed first). Renders:
`build/visual_review/b/home-pinning.png`, `home-pinned.png`,
`home-unpinning.png`, `home-unpinned.png` and the `progress-*` set.

### Fixed header, card shrinks at the top (owner request, 2026-12-04)

Replaces the two sections above. The green header stays still and the page
scrolls under it; its text fades out as the card rises. The nutrition card
moves up with the page over the header; when its top reaches 8 px below the
status bar it shrinks, with a 320 ms animation (height, corners and a
cross-fade from full to compact content), into the 70-high compact card that
stays there (`AppShrinkingPinnedCard` in `lib/core/widgets/`, instant when the
system turns animations off). The rest of the full card keeps scrolling under
the header, so no gap is left. Scrolling back grows the card again. Dragging
on a floating card scrolls the page (`AppScrollForwarder`). Tests:
`home_screen_test.dart` group pinned nutrition summary (header still, card
moves with the page, mid-animation height then 70 high at the top, back to
full; the first and third failed first). Renders: `build/visual_review/b/`.

### Header scrolls with the page again (owner request, 2026-12-04, later)

The fixed header did not work for the owner. The green header (Home, Progress,
Nutrition insights) scrolls up with the page again, with no fading text; the
status bar strip stays green. The nutrition card still shrinks into the
compact card when it reaches the top of the screen. Tests: "the green header
moves up with the page" (`home_screen_test.dart`) and "scrolls its header and
shrinks the card at the top" (`progress_pinned_test.dart`) failed first.
