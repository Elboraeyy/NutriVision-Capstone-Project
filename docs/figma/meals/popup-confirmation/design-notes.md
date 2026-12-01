# Popup Confirmation (meal saved) — design notes

```text
Figma file key: dEEUDD8LRXORixaknFbKe2
Node ID: 206:7452
Frame: Popup Confirmation (390×844)
Fetched: 2026-11-29
Status: implemented
Source: manual 2x PNG export "figma-exports/Popup Confirmation.png" (780×1688); no Figma MCP data
```

Labels: **Observed** = visible in `reference.png` or sampled from its pixels.
**Estimated** = measured by eye from the 2x export and converted to the 390
reference; check it during the visual comparison. There is no Figma layer data
for this frame, so exact font sizes, radii, shadows and spacing are estimates.

Code target: `meals/presentation/widgets/meal_saved_sheet.dart` (aligned by b29ac71)

## Layout (Observed; sizes Estimated)

- Scrim: black at 40% alpha (Observed pixel alpha 102/255).
- Bottom sheet (cream, top radius ≈ 32, drag handle):
  1. Lime ✓ circle (≈ 40) + "Meal saved to diary" 18 ExtraBold + "Oct 14 · Dinner · 6:30 PM".
  2. Meal row card (`surfaceGreen`): photo, "Chicken & quinoa bowl", "520 kcal · 40P · 54C · 16F".
  3. Dark green card "Today's diary updated" (lime) · "240 kcal remaining"; "1,760 kcal"; macro chips 125P 189C 56F; lime progress bar.
  4. "✓ Diary, Home nutrition & Progress updated — no retry needed" 13.
  5. Primary pill "View in diary" (lime ↗); outline pill "Return Home"; "You can edit this meal anytime in your diary."

## Token mapping (Observed by pixel sampling)

| Figma colour | Use | NutriVision token |
| --- | --- | --- |
| #000000 @ 40% | scrim | `Colors.black.withValues(alpha: 0.4)` (Observed; existing sheet barrier) |
| #B7D45A | check circle, progress | `AppColors.lime` |

All other colours on this frame match the palette summary in
[`../../app/ui-design-all-screens/design-notes.md`](../../app/ui-design-all-screens/design-notes.md#7-manual-export-palette).

## Typography (Estimated, PlusJakartaSans via the theme)

| Role | Size / weight (390 ref) | Wrap in |
| --- | --- | --- |
| Sheet title | 18 ExtraBold | `font(18)` |
| Total kcal | 28 ExtraBold | `font(28)` |

## Assets

Meal thumbnail (existing).

## States, interactions and feedback

Shown only after a successful save; the sheet itself is the success feedback (no extra toast).

## Accessibility

Announce the title when the sheet opens; buttons ≥ 48 high.

## Implementation (2026-11-29)

- Sheet: cream, top radius 32, scrim black 40%, content in a scroll view so
  small phones with large text scroll instead of overflowing.
- Header: lime 40 circle with a green ✓; title 18 ExtraBold (header + live
  region); date line 14 `mutedGreen`.
- Meal card: `surfaceGreen`, radius 24, rounded-square 64 thumbnail (radius
  16, icon fallback); name 16 ExtraBold; "520 kcal" 15 Bold `darkGreen`, then
  "· 40P · 54C · 16F" 15 `mutedGreen`.
- Totals card: `green`, radius 26; "Today's diary updated" 13 Bold `lime`;
  "kcal remaining" 13 white; total 28 ExtraBold; chips white 12% with
  P `softGreen`, C `yellow`, F `peach` labels; 6 high `lime` progress bar.
  Rows use `Wrap`, so on narrow widths the chips move under the total.
- Status line: `lime` check icon, 13 `mutedGreen`. "View in diary" reuses
  `MealPrimaryPillButton`; "Return Home" 52 outline pill, 15 Bold. Footnote 13.
- `_formatComma` replaced by `NumberFormat.decimalPattern()`; all fixed sizes
  wrapped in `AppResponsive`.

**Intentional differences:**
- Thumbnail uses the icon fallback; images will come from `image_url`
  (Supabase Storage). No local meal images.
- Date and totals come from the saved meal and today's in-memory meals.
- Text in the export is slightly narrower than in Flutter (Figma letter
  spacing is unknown without layer data), so long lines wrap a little earlier.
  This matches the other implemented meal screens.

Renders: `build/visual_review/meals/popup-confirmation/after/` (320×568,
390×844, 430×932 at text scale 1.0 and 1.3). Baseline: `.../before/`. No
overflow. At 390 each section is within ≈ 3–8 px of the reference.

**Known limitation (not changed):** Home "Log suggestion" opens the sheet
right after dispatching the save, before its result is known.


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
