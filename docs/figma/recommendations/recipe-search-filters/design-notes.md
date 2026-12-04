# Recipe Search & Filters — design notes

```text
Figma file key: dEEUDD8LRXORixaknFbKe2
Node ID: 206:6745
Frame: Recipe Search & Filters (390×1035)
Fetched: 2026-11-29
Status: implemented
Source: manual 2x PNG export "figma-exports/Recipe Search & Filters.png" (836×2076); no Figma MCP data
```

Labels: **Observed** = visible in `reference.png` or sampled from its pixels.
**Estimated** = measured by eye from the 2x export and converted to the 390
reference; check it during the visual comparison. There is no Figma layer data
for this frame, so exact font sizes, radii, shadows and spacing are estimates.

Code target: `recommendations/presentation/screens/recipe_search_screen.dart`

## Layout (Observed; sizes Estimated)
Export offset: 418 wide at 1x because the bottom navigation shadow bleeds; the frame starts at x = 14 (Observed opaque columns 28…807 at 2x). Subtract 14 when measuring.

Header "NutriVision" + "Saved recipes", **"Find your next meal."**, "A few ingredients. Plenty of possibilities." Search pill "Salmon". "Refine your recipes" card (`surfaceGreen`) with "Reset": "Ingredients you have" white search + chips (Oats, Berries, Salmon ✓), helper; Calories slider "Up to 550 kcal" (100–800); Protein slider "At least 25 g" (0–50 g+) — darkGreen active track, `trackGreen` inactive, lime thumb with green ring; primary pill "Show 1 recipe" (lime 🔍). "1 recipe matches" + one horizontal recipe card. Bottom navigation (Discover).

## Token mapping (Observed by pixel sampling)

| Figma colour | Use | NutriVision token |
| --- | --- | --- |
| #B7D45A | slider thumb | `AppColors.lime` |
| #CAD5BF | inactive track | `AppColors.trackGreen` (Estimated) |

All other colours on this frame match the palette summary in
[`../../app/ui-design-all-screens/design-notes.md`](../../app/ui-design-all-screens/design-notes.md#7-manual-export-palette).

## Typography (Estimated, PlusJakartaSans via the theme)

| Role | Size / weight (390 ref) | Wrap in |
| --- | --- | --- |
| Back / context label | 14 Bold, cream | `AppResponsive.font(context, 14)` |
| Header title | 30 ExtraBold, cream | `AppResponsive.font(context, 30)` |
| Header subtitle | 14 Regular, cream ~80% | `AppResponsive.font(context, 14)` |

## Assets

Recipe photo.

## States, interactions and feedback

No matches state needed.

## Accessibility

Sliders with value labels.

## Open questions

Grammar: "1 recipe matches" — keep or "1 recipe match".
