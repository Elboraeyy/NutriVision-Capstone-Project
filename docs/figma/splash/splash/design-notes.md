# Splash — design notes

```text
Figma file key: dEEUDD8LRXORixaknFbKe2
Node ID: 206:5741
Frame: Splash (390×900)
Fetched: 2026-11-29
Status: implemented
Source: manual 2x PNG export "figma-exports/Splash.png" (780×1800); no Figma MCP data
```

Labels: **Observed** = visible in `reference.png` or sampled from its pixels.
**Estimated** = measured by eye from the 2x export and converted to the 390
reference; check it during the visual comparison. There is no Figma layer data
for this frame, so exact font sizes, radii, shadows and spacing are estimates.

Code target: `splash/presentation/screens/splash_screen.dart`

## Layout (Observed; sizes Estimated)
Full `green` background; centred cream NutriVision logo mark (N with leaf) ≈ 130 wide above the cream "NutriVision" wordmark (≈ 36 ExtraBold). Logo centre ≈ y 440. No other content.

## Token mapping (Observed by pixel sampling)

| Figma colour | Use | NutriVision token |
| --- | --- | --- |
| #2A5240 | background | `AppColors.green` |
| #F7F4EC | logo + wordmark | `AppColors.cream` |

All other colours on this frame match the palette summary in
[`../../app/ui-design-all-screens/design-notes.md`](../../app/ui-design-all-screens/design-notes.md#7-manual-export-palette).

## Typography (Estimated, PlusJakartaSans via the theme)

| Role | Size / weight (390 ref) | Wrap in |
| --- | --- | --- |
| Wordmark | ≈ 36 ExtraBold (part of logo artwork?) | asset or `font(36)` |

## Assets

Logo mark (+ wordmark). Check `AppAssets` for an existing logo before exporting a new one.

## States, interactions and feedback

Static; navigation is timer/auth driven (existing).

## Accessibility

Logo semantic label "NutriVision".

## Open questions

Is the wordmark text or part of the logo image?

## Implementation (2026-11-29)

Status: implemented. Visual comparison (`build/visual_review/splash/splash/after/`,
render script `splash_render_test.dart`) at 390×900, 320×568 and 430×932:
the existing `SplashScreen` already matched. Logo 213×168 (Figma ≈ 213×169),
centred; Figma places it ≈ 10 pt higher and 4 pt further right, which is
within the export's measuring error. Wordmark is part of the logo SVG
(answers the open question). Only change: the logo now has the semantic
label "NutriVision". Timer/auth navigation unchanged.
