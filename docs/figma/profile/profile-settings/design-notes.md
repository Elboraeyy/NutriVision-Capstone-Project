# Profile & Settings — design notes

```text
Figma file key: dEEUDD8LRXORixaknFbKe2
Node ID: 206:6091
Frame: Profile & Settings (390×836)
Fetched: 2026-11-29
Status: implemented
Source: manual 2x PNG export "figma-exports/Profile & Settings.png" (780×1672); no Figma MCP data
```

Labels: **Observed** = visible in `reference.png` or sampled from its pixels.
**Estimated** = measured by eye from the 2x export and converted to the 390
reference; check it during the visual comparison. There is no Figma layer data
for this frame, so exact font sizes, radii, shadows and spacing are estimates.

Code target: `profile/presentation/screens/profile_screen.dart`

## Layout (Observed; sizes Estimated)
Header (≈ 169): "NutriVision", **"Profile & settings."**, "Your nutrition, your way." Profile card overlapping header (`surfaceGreen`): avatar ≈ 64 with dark ring, "Maya" 26 ExtraBold, "Your NutriVision profile". "Account settings" 18 ExtraBold. Settings card with rows (40 icon circle softGreen, title 15 ExtraBold, subtitle 12, ›, dividers): Goals & Dietary Preferences, Notifications Settings, Privacy & Data Management; Sign out row in red (icon on pale red circle, red title and subtitle, no chevron). Bottom nav (Profile).

## Token mapping (Observed by pixel sampling)

| Figma colour | Use | NutriVision token |
| --- | --- | --- |
| #C0392B | Sign out text/icon | **new token proposal** — differs from `AppColors.errorRed` #C64F45; recommend using `errorRed` |

All other colours on this frame match the palette summary in
[`../../app/ui-design-all-screens/design-notes.md`](../../app/ui-design-all-screens/design-notes.md#7-manual-export-palette).

## Typography (Estimated, PlusJakartaSans via the theme)

| Role | Size / weight (390 ref) | Wrap in |
| --- | --- | --- |
| Back / context label | 14 Bold, cream | `AppResponsive.font(context, 14)` |
| Header title | 30 ExtraBold, cream | `AppResponsive.font(context, 30)` |
| Header subtitle | 14 Regular, cream ~80% | `AppResponsive.font(context, 14)` |
| Name | 26 ExtraBold | `font(26)` |

## Assets

Avatar.

## States, interactions and feedback

Sign out opens the dialog.

## Accessibility

Sign out conveyed by icon + text, not colour alone.

## Open questions

Use `errorRed` instead of the Figma red?
