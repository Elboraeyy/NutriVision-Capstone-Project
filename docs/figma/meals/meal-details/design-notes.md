# Meal Details — design notes

```text
Figma file key: dEEUDD8LRXORixaknFbKe2
Node ID: 206:6964
Frame: Meal Details (390×1471)
Fetched: 2026-11-29
Status: implemented
Source: manual 2x PNG export "figma-exports/Meal Details.png" (780×2942); no Figma MCP data
```

Labels: **Observed** = visible in `reference.png` or sampled from its pixels.
**Estimated** = measured by eye from the 2x export and converted to the 390
reference; check it during the visual comparison. There is no Figma layer data
for this frame, so exact font sizes, radii, shadows and spacing are estimates.

Code target: `meals/presentation/screens/meal_details_screen.dart` + `widgets/meal_details_widgets.dart` (aligned by commit b29ac71, not yet compared)

## Layout (Observed; sizes Estimated)

1. Flow header: "← Back", **"Meal details"**, "Wednesday, Oct 14 · Lunch at 12:30 PM".
2. Meal photo ≈ 350×236, radius ≈ 24.
3. Status chip (`softGreen`, pill): "✓ Eaten · Included in daily totals".
4. Title "Chicken & quinoa bowl" 26 ExtraBold; "1 bowl · Logged at 12:30 PM" 14 mutedGreen.
5. Estimated nutrition card (`surfaceGreen`): "Estimated nutrition" + "For the whole bowl"; "520" 32 ExtraBold + "kcal";
   macro tiles Protein/Carbs/Fat (no progress bars here).
6. "What's in your bowl" 20 ExtraBold, "Estimated portions · 1 serving"; ingredient list card (`yellow`):
   name 15 Bold + description 12, trailing grams 15 ExtraBold, dividers.
7. Disclaimer 13 mutedGreen; primary pill "Edit entry" (lime label, lime circle ↗);
   outline pill "🗑 Delete meal" (text in a red-brown); helper "You'll be asked to confirm before deleting…";
   "Nutrition estimates, not medical advice."

## Token mapping (Observed by pixel sampling)

| Figma colour | Use | NutriVision token |
| --- | --- | --- |
| #F1E6B9 | ingredients card | `AppColors.yellow` |
| #EDF0E1 | nutrition card | `AppColors.surfaceGreen` |
| #884B3D | Delete meal text and icon | **No token.** Uses `AppColors.errorRed` (#C64F45); new-token proposal |
| #C9B3A8 | Delete meal outline | **No token.** Uses `AppColors.errorRed` at 40% alpha; new-token proposal |
| #D8D3AA | Ingredient row dividers | `AppColors.darkGreen` at 11% alpha over `yellow` (matches) |
| #E1E8D6 | Status chip, Protein tile | `AppColors.softGreen` |

All other colours on this frame match the palette summary in
[`../../app/ui-design-all-screens/design-notes.md`](../../app/ui-design-all-screens/design-notes.md#7-manual-export-palette).

## Typography (Estimated, PlusJakartaSans via the theme)

| Role | Size / weight (390 ref) | Wrap in |
| --- | --- | --- |
| Back / context label | 14 Bold, cream | `AppResponsive.font(context, 14)` |
| Header title | 30 ExtraBold, cream | `AppResponsive.font(context, 30)` |
| Header subtitle | 14 Regular, cream ~80% | `AppResponsive.font(context, 14)` |
| Meal title | 26 ExtraBold | `font(26)` |
| kcal big | 32 ExtraBold | `font(32)` |

## Assets

Meal photo (existing chicken & quinoa image).

## States, interactions and feedback

Delete requires confirmation, then offers undo (Observed copy). `AppToast` for delete success/undo and failure.

## Accessibility

Photo needs a semantic label; delete button must not rely on red alone (icon + text present).

## Open questions

None open; see the decisions below.

## Implementation (2026-11-29)

Code: `meals/presentation/screens/meal_details_screen.dart`,
`meals/presentation/widgets/meal_details_widgets.dart` (shared
`MealFlowHeader`, `bodyHeight: 140`).

| Item | Decision |
| --- | --- |
| Header | Shared `MealFlowHeader` ("Back", "Meal details", date · slot at time); the old `MealDetailsHeader` is removed |
| Photo | 236 high, radius 24, no shadow, semantic label "Photo of <meal>" |
| Status chip | "Eaten · Included in daily totals" (eaten), "Planned · Not in daily totals" (not eaten), "AI scan review · Not yet in diary" (scan review, before saving) |
| Ingredients | One `yellow` card with dividers (was separate cards with a raw hex colour). Row subtitles show the item's calculated kcal and macros: the model has no food description such as "Skinless, cooked", so Figma's descriptions are not shown |
| Portions line | "Estimated portions · N items" (Figma "· 1 serving"; no serving count exists in the data) |
| Nutrition subtitle | "For the whole meal" (Figma "For the whole bowl"; the container type is not in the data) |
| Primary button | Lime label and lime circle; ↗ for "Edit entry", ✓ for scan "Add to diary" |
| Delete helper | "You’ll be asked to confirm before deleting. Deleting removes this meal from your diary, Home and Progress totals." Figma's "Undo is available immediately after deletion." is omitted because no undo control exists |
| Scan review save | "Add to diary" is disabled while the save is in flight (prevents duplicate entries from repeated taps), re-enabled with an `AppToast` error after every failure, and becomes "Added to diary" (disabled) after success |

### Missing asset (pre-existing)

`assets/images/Chicken and quinoa bowl.png`, referenced by the in-memory seed
meal and the screen's fallback meal, does not exist in the repository, and no
food photos exist in `assets/`. The photo area therefore shows the icon
fallback in the app and in renders. Adding the Figma photo needs owner approval
(`asset-management.md`).

### Visual comparison

Renders: `build/visual_review/meals/meal-details/after/` (320×568, 390×844,
430×932, 390×844 and 320×568 at text scale 1.3, full length at 1.0 and 1.3,
and scan review). Baseline before the change: `.../before/`. No overflow at
any size. Header, photo, chip, title, nutrition card, ingredients card and
buttons are within 1–6 px of the reference. Differences: the photo (missing
asset), the text differences listed above, and the "Delete meal" colour
(errorRed instead of Figma's brown).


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
