# Home · Scan a meal flow

> **Superseded on 2026-12-02:** the scan never analyzed the photo (it always
> returned the same sample foods), so Home no longer offers it. Home logging
> is covered by `test/features/home_log_flow_test.dart`; see
> [`ai_safety_honesty.md`](ai_safety_honesty.md). The history below is kept
> for the record.

Owner report: the Scan Meal buttons did not work.

## Investigation (2026-11-29)

- Entry points: Home "Scan a meal" and the empty "Recently logged" card,
  both `pushNamed('meal-scan')`. No other screen has a scan action.
- Reproduced in widget tests (320×568, 390×844 with a notch, 390×844 @ 1.3,
  430×932) and in the web build in the browser: Home → Scanner → "Take
  photo" → Analyzing → "Continue to review" → Meal Details scan review all
  work. The broken callback could not be reproduced.
- Found and fixed: at 1.3 text scale the scanner's "Choose photo" / "Take
  photo" row overflowed by 23 px (labels now wrap inside flexible slots).
- Limitation: there is no camera or image-picker package, so both scanner
  buttons run the simulated analysis; a real camera needs a new dependency
  and owner approval.

## Update 2026-11-29 · capture button press state (owner manual test)

- Issue: "Choose photo" and "Take photo" gave no visible feedback; only a
  faint default ripple over the whole column, and navigation covered it at
  once.
- Change: both buttons rest as the softGreen gallery tile; while pressed each
  morphs (150 ms) into the dark-green shutter with a lime icon and a 76 ring.
  A drag-away cancel restores the tile. The tap callback runs once, after
  the morph; repeated taps during the morph are ignored.
- Cases: rest state for both; pressed state per button (other stays at
  rest); cancel restores; single callback after the morph; no overflow at
  320×568 and 430×932, text scale 1.0 and 1.3.

## Tests

`test/features/home_scan_flow_test.dart`,
`test/features/camera_scanner_capture_test.dart`.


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
