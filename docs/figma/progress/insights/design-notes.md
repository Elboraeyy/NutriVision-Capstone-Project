# Insights — design notes

```text
Figma file key: dEEUDD8LRXORixaknFbKe2
Node ID: 206:6202
Frame: Insights (390×1135)
Fetched: 2026-11-29
Status: implemented
Source: manual 2x PNG export "figma-exports/Insights.png" (780×2270); no Figma MCP data
```

Labels: **Observed** = visible in `reference.png` or sampled from its pixels.
**Estimated** = measured by eye from the 2x export and converted to the 390
reference; check it during the visual comparison. There is no Figma layer data
for this frame, so exact font sizes, radii, shadows and spacing are estimates.

Code target: `progress/presentation/screens/insights_screen.dart`

## Layout (Observed; sizes Estimated)
Header: "NutriVision" + avatar, **"Nutrition insights."**, "Small, practical steps. No guesswork.", period selector pill (softGreen, calendar icon, "Oct 8–14 · This week ⌄") overlapping the header. "Today vs. your targets" card (lime "Oct 14" chip) with four bars and "… remaining" / "Target …" captions; legend. Yellow card "💡 A next-meal idea · Today only", "35 g protein remaining" 22 ExtraBold, body. softGreen card "Patterns need more time" + "Oct 8–14 · 1 of 7 days available" + body. "A note on these numbers" + body. Bottom nav (Progress).

## Token mapping (Observed by pixel sampling)

| Figma colour | Use | NutriVision token |
| --- | --- | --- |
| #F1E6B9 | next-meal card | `AppColors.yellow` |
| #E1E8D6 | patterns card, period pill | `AppColors.softGreen` |

All other colours on this frame match the palette summary in
[`../../app/ui-design-all-screens/design-notes.md`](../../app/ui-design-all-screens/design-notes.md#7-manual-export-palette).

## Typography (Estimated, PlusJakartaSans via the theme)

| Role | Size / weight (390 ref) | Wrap in |
| --- | --- | --- |
| Back / context label | 14 Bold, cream | `AppResponsive.font(context, 14)` |
| Header title | 30 ExtraBold, cream | `AppResponsive.font(context, 30)` |
| Header subtitle | 14 Regular, cream ~80% | `AppResponsive.font(context, 14)` |

## Assets

Avatar.

## States, interactions and feedback

Period change reloads (async).

## Accessibility

Period selector labelled.

## Open questions

Insights shows the bottom navigation although it is pushed from Progress — keep it?
