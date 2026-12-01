# Edit Entry — design notes

```text
Figma file key: dEEUDD8LRXORixaknFbKe2
Node ID: 206:7560
Frame: Edit Entry (390×1325)
Fetched: 2026-11-29
Status: implemented
Source: manual 2x PNG export "figma-exports/Edit Entry.png" (780×2650); no Figma MCP data
```

Labels: **Observed** = visible in `reference.png` or sampled from its pixels.
**Estimated** = measured by eye from the 2x export and converted to the 390
reference; check it during the visual comparison. There is no Figma layer data
for this frame, so exact font sizes, radii, shadows and spacing are estimates.

Code target: `meals/presentation/screens/meal_screen.dart` + `widgets/meal_review_widgets.dart` (route `meal-review`, aligned by b29ac71)

## Layout (Observed; sizes Estimated)

1. Flow header: "← Back", **"Make it your meal"**, "AI results & review · Not yet in your diary".
2. Thumbnail (≈ 66 circle photo) + "Meal name" label + outlined field "Chicken & quinoa bowl" ✎.
3. Row: occasion dropdown "Dinner ⌄" | time field "Today · 6:30 PM" ✎ (outlined pills, cream fill).
4. "Foods & portions" 18 ExtraBold, "Correct detected foods and portions before saving."
5. Food cards (`surfaceGreen`, radius ≈ 20): name field ✎ + 🗑; "Est. portion" label, numeric field (100) and unit dropdown "g ⌄".
   Avocado row label "Est. portion · check".
6. Outline pill "+ Add a missed food".
7. Warning banner (`yellow`): ⓘ "Avocado portion may need checking" / "Check the amount before saving."
8. Estimated nutrition card: "520 kcal" + macro tiles.
9. Disclaimer; primary pill "Confirm & save" with lime ✓ circle; helper "Confirmed food updates Diary, Home and Progress together."

## Token mapping (Observed by pixel sampling)

| Figma colour | Use | NutriVision token |
| --- | --- | --- |
| #EDF0E1 | food cards, nutrition card | `AppColors.surfaceGreen` |
| #F1E6B9 | warning banner | `AppColors.yellow` |

All other colours on this frame match the palette summary in
[`../../app/ui-design-all-screens/design-notes.md`](../../app/ui-design-all-screens/design-notes.md#7-manual-export-palette).

## Typography (Estimated, PlusJakartaSans via the theme)

| Role | Size / weight (390 ref) | Wrap in |
| --- | --- | --- |
| Back / context label | 14 Bold, cream | `AppResponsive.font(context, 14)` |
| Header title | 30 ExtraBold, cream | `AppResponsive.font(context, 30)` |
| Header subtitle | 14 Regular, cream ~80% | `AppResponsive.font(context, 14)` |
| Section | 18 ExtraBold | `font(18)` |
| Field value | 15 Bold | `font(15)` |

## Assets

Meal thumbnail (existing image).

## States, interactions and feedback

Validation blockers (empty name, zero portion) → `AppToast.warning`; save success/failure → toast. Warning banner is persistent UI, not a toast.

## Accessibility

Edit/delete icons need labels ("Edit Grilled chicken", "Remove Grilled chicken"); warning uses an icon + text.

## Implementation (2026-11-29)

- Header: shared `MealFlowHeader` at `MealFlowHeader.height` (same 177 Figma
  flow header as Camera Scanner and Analyzing Meal). The screen-specific
  `MealReviewHeader` was removed.
- Fields: cream fill, `borderGreen` outline; meal name radius 18, occasion and
  time are pills; `minHeight` instead of fixed heights so large text grows them.
- Food cards: `surfaceGreen`, radius 20, no outline; per-food kcal/macro line
  and the item-count chip removed (not in Figma). "Est. portion · check" uses
  `mutedGreen` (the hard-coded `0xFF946200` was removed).
- Warning: ⓘ icon, 14.5 Bold title / 13 body. Nutrition card: `surfaceGreen`,
  kcal 32 ExtraBold `green` on the title row, Protein tile `softGreen`.
- Disclaimer copy now matches Figma. Primary action reuses
  `MealPrimaryPillButton` (lime label, ✓ circle).
- Save: "Confirm & save" is disabled while a save is in flight; a failure shows
  an `AppToast` error and re-enables it (same pattern as Meal Details).

**Intentional differences:**
- Thumbnail uses the icon fallback; images will come from `image_url`
  (Supabase Storage). No local meal images.
- Values (487 kcal, 120 g chicken, occasion, time) come from the in-memory
  nutrition catalog and the current clock.
- The header sits ≈ 8 px lower because the real status-bar inset (47) is
  larger than Figma's drawn status bar. This matches the other flow screens.

Renders: `build/visual_review/meals/edit-entry/after/` (320×568, 390×844,
430×932 at text scale 1.0 and 1.3, top and end of scroll, plus a 390×1325
full-length render). Baseline: `.../before/`. No overflow. Below the header,
section positions match the reference within ≈ 1–6 px. At 320 px with 1.3 text
scale, long meal names and the time label are cut off with an ellipsis; the
full values remain in the semantics labels.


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
