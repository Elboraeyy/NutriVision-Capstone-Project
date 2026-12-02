# Insights Test Plan

## Scope

Presentation alignment of `InsightsScreen` (route `insights`,
`/progress/insights`) with Figma frame `206:6202` "Insights" (see
`docs/figma/progress/insights/design-notes.md`). `ProgressBloc`, domain,
data, routes and dependencies are unchanged.

Changes:

- `insights_screen.dart` rewritten: the header (shared `ProgressTabHeader`)
  with the period pill scrolls with the cards; a green strip stays behind the
  status bar (same pattern as Progress).
- `progress_widgets.dart`:
  - `ProgressTabHeader` gained optional `bodyHeight`, `textHeight`,
    `backLabel` / `onBack` and `bottom` (Progress keeps its defaults).
  - `TodayNutritionCard` gained optional `title`, `chipLabel`,
    `valueSuffix`, `showRemaining` ("… remaining" captions) and `footnote`;
    its captions are now flexible so long values wrap.
  - New `InsightsPeriodPill`, `NextMealIdeaCard`, `InsightsPatternCard`,
    `InsightsNoteSection` and the shared `progressDateSpan` ("Oct 8–14").
  - Removed the old `ProgressHeader`, `DateRangeSelectorPill`,
    `InsightComparisonCard`, `InsightSuggestionCard`, `PatternsStatusCard`
    and `TransparencyNote` (only used here, with hard-coded colours).

Decisions (2026-11-29):

- The existing period behaviour stays: Today / Last 7 days / Last 30 days
  from the shared bloc. The pill reads "<span> · <period>" ("Nov 29 · Today",
  "Nov 23–29 · Last 7 days"). Figma shows "This week" while the card is
  today-only; the data layer has no calendar-week range.
- Today: "Today vs. your targets", date chip, Figma subtitle and footnote.
  Averages: "Daily average vs. your targets", span chip, the repository's
  scope line, "avg / day" values, and the averaging note appended to "A note
  on these numbers".
- "‹ Progress" replaces "NutriVision" in the header: Insights is pushed from
  Progress and needs a visible way back (Figma open question). The bottom
  navigation stays (Progress tab returns to Progress).
- The next-meal card keeps the data headline (e.g. "Close your 46 g protein
  gap") and its action link (e.g. "Browse safe recipes"), not in Figma.
- "Patterns need more time" is used while there isn't enough data;
  otherwise the data title ("Active rhythm", "Weekly consistency").
- The failure toast was removed; failures show inline with "Try again".

## Verification Cases

1. Period labels for today, 7 and 30 days (unit test).
2. Header (back, avatar, title, subtitle, period pill), the comparison card
   (title, date chip, subtitle, "logged" values, "remaining" captions,
   targets, footnote), the next-meal card, the patterns card and the note.
3. The period picker switches to the 7-day average (title, "avg / day",
   "Based on your average", averaging note).
4. The suggestion action opens its destination.
5. "Progress" goes back.
6. A failed load shows "Try again" (no exception text), which recovers.
7. No overflow at 320×568, 390×844, 430×932 and text scale 1.0 / 1.3, also
   after switching to 30 days (the picker sheet scrolls on small screens).
8. Accessibility: the pill reads "Period, …" with a hint; card titles are
   headers; comparison rows read as one label each.

## Executable Proof

- [`test/features/insights_screen_test.dart`](../../../test/features/insights_screen_test.dart)
  covers cases 1–7.
- [`test/features/progress_test.dart`](../../../test/features/progress_test.dart)
  covers the repository, bloc and a range switch.
- Visual comparison: local renders in
  `build/visual_review/progress/insights/after/`.

## Tips from your data (2026-12-02)

Insights shows up to three tips under the next-meal idea. `NutritionTipEngine`
(`lib/features/progress/data/services/`) builds them from the user's own
numbers: protein and calories over the last completed logged days (needs 3),
today's protein after 15:00, fat, water after 14:00, a skipped breakfast
(needs 4 logged days), logging consistency, and streaks. Every tip states the
numbers it uses. A recipe is named only when the catalog has an allergy-safe
(and diet-matching) one for the slot that fits; the tip then offers "View
recipe". "Ask AI about this" opens the chat with the question in the message
box, not sent. No tips are shown when there is nothing true to say. The tips
use no AI call and work offline (without the catalog, tips have no recipe).
Tests: `nutrition_tip_engine_test.dart`, `progress_tips_test.dart`, and the
prefill case in `ai_conversation_screen_test.dart`.
