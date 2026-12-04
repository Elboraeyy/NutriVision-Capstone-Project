# Progress Tab Test Plan

## Scope

Presentation alignment of `ProgressScreen` (route `progress`) with Figma
frame `206:6306` "Progress" (see
`docs/figma/progress/progress/design-notes.md`). `ProgressBloc`, domain,
data, routes and dependencies are unchanged; Insights (#28) still uses
`ProgressHeader` and its own widgets unchanged.

Changes:

- `progress_widgets.dart`: new `ProgressTabHeader` (green backdrop,
  "NutriVision", profile avatar, "Your progress.", subtitle with the user's
  first name), `TodayNutritionCard` (four full-width rows: label, "… logged",
  dark green bar on the light track, "0 …" / "Target …"), `WeeklyProgressCard`
  (date range, day-of-month header, six earlier days with a dash for no data
  or a mini bar, today's value and bar, legend), `InsightsLinkRow`. The old
  `DailyIntakeFloatingCard`, `_CompactNutrientTile`, `WeeklyNutritionCard`,
  `_WeeklyNutrientRow` and `InsightsLinkCard` (only used here, with
  hard-coded colours) were replaced.
- `progress_screen.dart` rewritten.

Decisions (2026-11-29):

- The header and both cards scroll together (a green strip stays behind the
  status bar). The Figma card is ~340 high; as a fixed floating card it would
  leave almost no room on small phones.
- Copy follows Figma ("Today’s nutrition", "Daily", "From logged food", the
  disclaimer and legend) in the presentation layer; the repository strings,
  shared with Insights, are unchanged. The date line says "No meals logged
  yet" when nothing is logged today; the legend drops "Only today is
  available…" once earlier days have data.
- Week dates are derived from today (the snapshot holds the last seven days
  ending today); the range reads "Oct 8–14" (or "Oct 30–Nov 5").
- Progress always shows the `today` range: if the shared bloc holds another
  range (left by Insights), it asks for today again, but never while Insights
  is on top.
- The failure toast was removed; a failed load shows "Couldn’t load your
  progress" with "Try again" inline.

## Verification Cases

1. Header (name, avatar, title, subtitle), Today's nutrition with "Daily",
   the date line, four rows with logged values, targets and semantics,
   disclaimer; This week with range, "Day in <Month>", "<day> · Today", four
   rows, today's value, and the "only today" legend; the insights link.
2. Earlier logged days are announced and change the legend.
3. No meals today: "No meals logged yet", "0 kcal logged", today "no data".
4. The avatar opens Profile; "Explore nutrition insights" opens Insights.
5. A non-today range in the bloc switches back to today.
6. A failed load shows "Try again" (no exception text), which recovers.
7. No overflow at 320×568, 390×844, 430×932 and text scale 1.0 / 1.3 while
   scrolling to the end.
8. Accessibility: header semantics; each today row and weekly row reads as
   one label (value, target, percent / logged days); dashes are explained
   by the legend.

## Executable Proof

- [`test/features/progress_screen_test.dart`](../../../test/features/progress_screen_test.dart)
  covers cases 1–7.
- [`test/features/progress_test.dart`](../../../test/features/progress_test.dart)
  covers the repository, bloc and Insights.
- Visual comparison: local renders in
  `build/visual_review/progress/progress/after/`.

## Truthfulness fixes (2026-12-02)

- 7- and 30-day averages use completed days only; today is left out until it
  ends. When today is the only logged day the status chip says "Today so far"
  and the note says averages start tomorrow. Coverage and streak still count
  today.
- Protein ideas compare allergies through `Allergens` ("Milk" and "Dairy" both
  remove yogurt; "Soy" and "Fish" likewise).
- The "On track" text no longer claims it honors dietary preferences.
Tests: `test/features/progress_test.dart` ("Progress is truthful"; the milk,
today-only, and unfinished-today cases fail on the old code).

## Pinned header and summary (owner request, 2026-12-03)

On Progress and Nutrition insights the header and nutrition card scroll with
the page as before; once the card has scrolled away (220 px at the 390
reference, back under 160 px), a fixed green header with the page title and a
compact summary under it slide in (`ProgressScrollFrame`): calories against
the target in the progress text colour, then P/C/F grams with small coloured
bars. Tapping it returns to the top, where the full card is again. Instant
when animations are off; screen readers hear every value. The page's scroll
controller is the primary one, so tapping the current tab still scrolls to
the top.

Executable tests: `test/features/progress_pinned_test.dart` (both pages pin
and unpin; it fits at 320 and 430 wide with text scale 1.3; all failed
first).

### Pinned card alone on top (owner report, 2026-12-04)

The page scrolling under the pinned header showed around the compact card. A
cream backdrop (`pinned-backdrop`) now covers the screen from the top to below
the card, so only the green header and the card show there. Test: the
"pins its header" cases in `progress_pinned_test.dart` check the backdrop
(failed first: no backdrop).
Update (owner report, 2026-12-04): the backdrop now fades out below the card
instead of a hard cut, the pinned header slides with a fade, and the card
uses `AppShadows.floating` (see `home.md`, "Smooth return and soft edge").

### Fixed header, card shrinks at the top (owner request, 2026-12-04)

Progress and Nutrition insights now behave like Home: `ProgressTabHeader` is
fixed above the page (its content fades as the card rises), the nutrition
card wrapped with `pinnable` rises over it, and at the top it shrinks into the
66-high compact summary with `AppShrinkingPinnedCard`; the rest of the card
keeps scrolling under the header. The earlier slide-in header and backdrop
(`AppPinnedSummaryHeader`) are removed. Tests: `progress_pinned_test.dart`
(header still, mid-animation height, compact at the top, tap to top; both
screens failed first).
