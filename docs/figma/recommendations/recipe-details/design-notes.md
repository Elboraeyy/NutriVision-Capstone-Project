# Recipe Details — design notes

```text
Figma file key: dEEUDD8LRXORixaknFbKe2
Node ID: 206:6617
Frame: Recipe Details (390×1869)
Fetched: 2026-11-29
Status: implemented
Source: manual 2x PNG export "figma-exports/Recipe Details.png" (836×3744); no Figma MCP data
```

Labels: **Observed** = visible in `reference.png` or sampled from its pixels.
**Estimated** = measured by eye from the 2x export and converted to the 390
reference; check it during the visual comparison. There is no Figma layer data
for this frame, so exact font sizes, radii, shadows and spacing are estimates.

Code target: `recommendations/presentation/screens/recipe_details_screen.dart` + `widgets/recipe_details_widgets.dart`

## Layout (Observed; sizes Estimated)
Export offset: 418 wide at 1x because the bottom navigation shadow bleeds; the frame starts at x = 14 (Observed opaque columns 28…807 at 2x). Subtract 14 when measuring.

1. Header "‹ Back", **"Recipe details"**, "A fresh favorite, step by step."
2. Photo ≈ 350×230 radius ≈ 20; title "Lemon salmon & couscous" 28 ExtraBold; chips "25 min total" (outline), "Easy" (yellow), "30 g protein / serving" (surfaceGreen); description 15.
3. "What you'll need" 20 ExtraBold; ingredient rows with dividers (name 15, amount 15 Bold right).
4. "Let's get cooking" + "Prep 10 · Cook 15 min"; four numbered steps (softGreen number circle, step title 15 Bold, body 14).
5. "Estimated nutrition" card: per-serving tiles 420 kcal / 30 g Protein / 48 g Carbs (yellow) / 12 g Fat (peach); disclaimer.
6. Outline pill "📅 Add to Meal Plan"; helper "Review serving, date and meal before confirming…".
7. Bottom navigation (Discover).

## Token mapping (Observed by pixel sampling)

| Figma colour | Use | NutriVision token |
| --- | --- | --- |
| #F1E6B9 / #F2D7C8 | Carbs / Fat tiles | `yellow` / `peach` |

All other colours on this frame match the palette summary in
[`../../app/ui-design-all-screens/design-notes.md`](../../app/ui-design-all-screens/design-notes.md#7-manual-export-palette).

## Typography (Estimated, PlusJakartaSans via the theme)

| Role | Size / weight (390 ref) | Wrap in |
| --- | --- | --- |
| Back / context label | 14 Bold, cream | `AppResponsive.font(context, 14)` |
| Header title | 30 ExtraBold, cream | `AppResponsive.font(context, 30)` |
| Header subtitle | 14 Regular, cream ~80% | `AppResponsive.font(context, 14)` |
| Recipe title | 28 ExtraBold | `font(28)` |

## Assets

Recipe photo.

## States, interactions and feedback

Add to Meal Plan opens Popup Confirmation 2.

## Accessibility

Steps as an ordered list.

## Open questions

Figma defect: the "Profile" icon in the bottom navigation renders as a small circle — use the standard nav bar.

## Update 2026-11-29 · owner UI review fixes

The extra "Log to today’s diary" action was removed; the actions now match
the frame ("Add to Meal Plan" + helper).
