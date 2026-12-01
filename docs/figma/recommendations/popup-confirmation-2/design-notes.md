# Popup Confirmation 2 (recipe → plan sheet) — design notes

```text
Figma file key: dEEUDD8LRXORixaknFbKe2
Node ID: 206:8301
Frame: Popup Confirmation 2 (390×748)
Fetched: 2026-11-29
Status: implemented
Source: manual 2x PNG export "figma-exports/Popup Confirmation 2.png" (780×1496); no Figma MCP data
```

Labels: **Observed** = visible in `reference.png` or sampled from its pixels.
**Estimated** = measured by eye from the 2x export and converted to the 390
reference; check it during the visual comparison. There is no Figma layer data
for this frame, so exact font sizes, radii, shadows and spacing are estimates.

Code target: bottom sheet in `recommendations/presentation/widgets/recipe_details_widgets.dart`

## Layout (Observed; sizes Estimated)
Scrim black 40% (Observed alpha). Cream sheet (top radius ≈ 32, handle): recipe card (`surfaceGreen`) with photo ≈ 96×130, "Lemon salmon & couscous", "25 min · Easy", chips 420 kcal / 30 g P / 48 g C (yellow) / 12 g F (peach). Row: "Lunch ⌄" dropdown | "Today · 12:30 PM ✎". Primary pill "Add to Meal Plan" (lime calendar-plus); outline pill "Cancel - back to recipe"; helper "After adding, return to recipe or view Meal Plan. Nothing counts as eaten."

## Token mapping (Observed by pixel sampling)

| Figma colour | Use | NutriVision token |
| --- | --- | --- |
| #000000 @ 40% | scrim | sheet barrier colour |

All other colours on this frame match the palette summary in
[`../../app/ui-design-all-screens/design-notes.md`](../../app/ui-design-all-screens/design-notes.md#7-manual-export-palette).

## Typography (Estimated, PlusJakartaSans via the theme)

| Role | Size / weight (390 ref) | Wrap in |
| --- | --- | --- |
| Recipe title | 16 ExtraBold | `font(16)` |

## Assets

Recipe photo.

## States, interactions and feedback

Add success → `AppToast.success` (async write); failure → error.

## Accessibility

Sheet title announced.

## Open questions

Copy uses a hyphen "Cancel - back to recipe"; use an en dash?
