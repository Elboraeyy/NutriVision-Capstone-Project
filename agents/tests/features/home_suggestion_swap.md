# Home AI suggestion · Swap

Feature: `lib/features/home` (Home dashboard AI suggestion card).

## Behaviour

- The green AI suggestion card has an outlined lime "Swap" pill next to
  "Add to diary". Swap dispatches `HomeSuggestionSwapRequested`;
  `HomeBloc` calls the `SwapHomeSuggestion` use case, which calls
  `HomeRepository.swapSuggestion()`.
- The repository rotates through the ranked recommended recipes, which are
  already filtered for the user's allergies and diet, and returns the
  refreshed dashboard. Only the suggestion changes.
- While swapping the pill shows a spinner and is disabled. A failure keeps
  the current suggestion and shows an `AppToast` error ("Couldn’t find
  another suggestion. Try again."); success needs no toast because the card
  visibly changes.
- Local, rule-based selection only; nothing is presented as a live AI call.

## Tests

`test/features/home_suggestion_swap_test.dart`: repository rotation and
allergy safety, bloc success and failure, widget swap at 320×568 @ 1.3,
390×844 @ 1.0 and 430×932 @ 1.3 with no overflow.

## Update 2026-11-29 · swap button matches Figma (owner manual test)

- Issue: the swap action was an outlined lime "Swap" text pill grouped on the
  right with "Add to diary"; Figma (`docs/figma/home/home/reference.png`)
  shows an icon-only 36 lime circle with a green refresh glyph on the left.
- Change: `_SwapSuggestionButton` is a 36 lime circle with
  `Icons.sync_rounded` (green, 20); while swapping it shows a green spinner
  and is disabled. Actions are one row: swap left, "Add to diary" right.
  Semantics labels are unchanged ("Swap <meal> for another suggestion",
  "Finding another suggestion"); tooltip "Swap suggestion".
- Cases: no visible "Swap" text; refresh icon inside the swap circle;
  circle is square; swap sits left of and on the same row as "Add to diary"
  at 320×568 @ 1.3, 390×844 @ 1.0 and 430×932 @ 1.3; swap still replaces
  the suggestion.
