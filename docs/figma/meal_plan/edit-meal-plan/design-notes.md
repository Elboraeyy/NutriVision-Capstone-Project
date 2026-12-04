# Edit Meal Plan — design notes

```text
Figma file key: dEEUDD8LRXORixaknFbKe2
Node ID: 206:5118
Frame: Edit Meal Plan (390×1680)
Fetched: 2026-11-29
Status: implemented
Source: manual 2x PNG export "figma-exports/Edit Meal Plan.png" (780×3360); no Figma MCP data
```

Labels: **Observed** = visible in `reference.png` or sampled from its pixels.
**Estimated** = measured by eye from the 2x export and converted to the 390
reference; check it during the visual comparison. There is no Figma layer data
for this frame, so exact font sizes, radii, shadows and spacing are estimates.

Code target: `meal_plan/presentation/screens/edit_meal_plan_screen.dart`

## Layout (Observed; sizes Estimated)
Header (≈ 174): "← Back", **"A good day ahead."**, "Thursday, Oct 15, 2026 · Daily Meal Plan". Planned nutrition card (as Meal Plan). "On your menu" then four large meal cards (peach / yellow / surfaceGreen / softGreen): photo ≈ 88, meal slot · time, name, kcal, macro line, bold allergen line ("Allergens: Milk · oats: check gluten label"), two outline pills "⟳ Generate new meal" and "↗ Replace meal from Discover". Footnote about replacements and allergens. No bottom nav.

## Token mapping (Observed by pixel sampling)

| Figma colour | Use | NutriVision token |
| --- | --- | --- |
| #F2D7C8 / #F1E6B9 | meal cards | `peach` / `yellow` |

All other colours on this frame match the palette summary in
[`../../app/ui-design-all-screens/design-notes.md`](../../app/ui-design-all-screens/design-notes.md#7-manual-export-palette).

## Typography (Estimated, PlusJakartaSans via the theme)

| Role | Size / weight (390 ref) | Wrap in |
| --- | --- | --- |
| Back / context label | 14 Bold, cream | `AppResponsive.font(context, 14)` |
| Header title | 30 ExtraBold, cream | `AppResponsive.font(context, 30)` |
| Header subtitle | 14 Regular, cream ~80% | `AppResponsive.font(context, 14)` |

## Assets

Meal photos (existing).

## States, interactions and feedback

Generate new meal is async → loading on the card, `AppToast.error` on failure.

## Accessibility

Two actions per card need distinct labels including the meal name.

## Open questions

None.

## Implementation (2026-11-29)

- Header: shared `AppFlowHeader` (body height 134 = the 174 flow header):
  "Back", "A good day ahead.", "<Weekday, Mon d, yyyy> · Daily Meal Plan".
- One scrolling body: `PlannedNutritionCard` (restyled with Meal Plan),
  "On your menu" 20 ExtraBold, meal cards, footnote 13. The nutrition card no
  longer floats over the header (it covered the first meal card at 320 / 1.3).
- `PlannedMealCard` (shared): one colour for every card,
  `plannedMealCardColor` (`surfaceGreen`; owner request 2026-12-03, replaces
  the Figma colour order), via the `color` parameter; 88 photo (radius 20,
  icon fallback); slot · time 13, name 16 ExtraBold, "Est. N kcal" 14
  SemiBold; macro line 14; bold allergen line only when allergens are
  declared ("Contains: X" → "Allergens: X"); full-width outline pills
  "Generate new meal" (⟳) and "Replace meal from Discover" (↗), 40 high, with
  per-meal semantic labels. While one meal regenerates it shows
  "Generating…" and every card's actions are disabled.
- Removed (owner decision): "Save plan changes" (redundant; it reported
  success before the result and closed the screen) and the "Tap swap to
  cycle" chip. The footnote now says changes save as you make them.
- Toasts fire once per new Bloc message; the raw cycle error is replaced by
  "Couldn’t generate a new meal. Try again."

**Intentional differences:** real plan data and dates; photos load from the
plan's image URLs with an icon fallback; action pills are 40 high (Figma
≈ 35) for touch targets, so each card is ≈ 17 px taller.

**Shared-card impact:** AI Plan Generate (draft cards, "as in Edit Meal
Plan") and Weekly Meal Plan (no actions; "Log meal" / "Logged" kept) now use
this card.

Renders: `build/visual_review/meal_plan/edit-meal-plan/after/` (320×568,
390×844, 430×932 at text scale 1.0 and 1.3, top and end, plus 390×1680 full
length). Baseline: `.../before/`. No overflow.
