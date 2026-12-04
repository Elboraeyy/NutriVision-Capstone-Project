# Saved Recipes — design notes

```text
Figma file key: dEEUDD8LRXORixaknFbKe2
Node ID: 206:6540
Frame: Saved Recipes (390×1052)
Fetched: 2026-11-29
Status: implemented
Source: manual 2x PNG export "figma-exports/Saved Recipes.png" (836×2110); no Figma MCP data
```

Labels: **Observed** = visible in `reference.png` or sampled from its pixels.
**Estimated** = measured by eye from the 2x export and converted to the 390
reference; check it during the visual comparison. There is no Figma layer data
for this frame, so exact font sizes, radii, shadows and spacing are estimates.

Code target: `recommendations/presentation/screens/saved_recipes_screen.dart`

## Layout (Observed; sizes Estimated)
Export offset: 418 wide at 1x because the bottom navigation shadow bleeds; the frame starts at x = 14 (Observed opaque columns 28…807 at 2x). Subtract 14 when measuring.

Header "‹ Discover" + filled "🔖 Saved recipes", **"Your little recipe book."**, "The good ones, ready when you are." Search pill "Search saved recipes". "3 saved recipes" + "Recently saved ↓" sort. Featured + two horizontal recipe cards, bookmark shown as lime filled circle (saved). Bottom navigation (Discover).

## Token mapping (Observed by pixel sampling)

| Figma colour | Use | NutriVision token |
| --- | --- | --- |
| #B7D45A | saved bookmark | `AppColors.lime` |

All other colours on this frame match the palette summary in
[`../../app/ui-design-all-screens/design-notes.md`](../../app/ui-design-all-screens/design-notes.md#7-manual-export-palette).

## Typography (Estimated, PlusJakartaSans via the theme)

| Role | Size / weight (390 ref) | Wrap in |
| --- | --- | --- |
| Back / context label | 14 Bold, cream | `AppResponsive.font(context, 14)` |
| Header title | 30 ExtraBold, cream | `AppResponsive.font(context, 30)` |
| Header subtitle | 14 Regular, cream ~80% | `AppResponsive.font(context, 14)` |

## Assets

Recipe photos.

## States, interactions and feedback

Empty saved list state needed; un-save visible in UI (an undo `AppToast.info` is optional).

## Accessibility

Bookmark state not by colour alone (filled icon).

## Open questions

None.
