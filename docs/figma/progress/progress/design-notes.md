# Progress — design notes

```text
Figma file key: dEEUDD8LRXORixaknFbKe2
Node ID: 206:6306
Frame: Progress (390×1111)
Fetched: 2026-11-29
Status: implemented
Source: manual 2x PNG export "figma-exports/Progress.png" (780×2222); no Figma MCP data
```

Labels: **Observed** = visible in `reference.png` or sampled from its pixels.
**Estimated** = measured by eye from the 2x export and converted to the 390
reference; check it during the visual comparison. There is no Figma layer data
for this frame, so exact font sizes, radii, shadows and spacing are estimates.

Code target: `progress/presentation/screens/progress_screen.dart`

## Layout (Observed; sizes Estimated)
Header (≈ 154): "NutriVision" + avatar (≈ 40), **"Your progress."**, "A little perspective on your day, Maya." Floating card overlapping the header (`surfaceGreen`): "Today's nutrition" + lime "Daily" chip; "Wednesday, Oct 14 · From logged food"; four metric rows (Calories, Protein, Carbohydrates, Fat): label 15 Bold, value "1,240 kcal logged" 14 ExtraBold, full-width bar (darkGreen on trackGreen), "0 kcal" / "Target 2,000 kcal" 12. Footnote. "This week" card + "Oct 8–14": day columns 8…13 + "14 · Today", four rows with dashes for no data and a mini bar for today; legend "— No data, not zero…". Link row "Explore nutrition insights ↗". Bottom nav (Progress).

## Token mapping (Observed by pixel sampling)

| Figma colour | Use | NutriVision token |
| --- | --- | --- |
| #203E30 | bar fill | `AppColors.darkGreen` |
| #CAD5BF | bar track | `AppColors.trackGreen` |

All other colours on this frame match the palette summary in
[`../../app/ui-design-all-screens/design-notes.md`](../../app/ui-design-all-screens/design-notes.md#7-manual-export-palette).

## Typography (Estimated, PlusJakartaSans via the theme)

| Role | Size / weight (390 ref) | Wrap in |
| --- | --- | --- |
| Back / context label | 14 Bold, cream | `AppResponsive.font(context, 14)` |
| Header title | 30 ExtraBold, cream | `AppResponsive.font(context, 30)` |
| Header subtitle | 14 Regular, cream ~80% | `AppResponsive.font(context, 14)` |
| Card title | 18 ExtraBold | `font(18)` |

## Assets

Avatar (existing profile image).

## States, interactions and feedback

No-data handled with dashes (Observed).

## Accessibility

Bars need value semantics; dashes explained by text.

## Open questions

None.
