# Welcome — design notes

```text
Figma file key: dEEUDD8LRXORixaknFbKe2
Node ID: 206:5696
Frame: Welcome (390×900)
Fetched: 2026-11-29
Status: implemented
Source: manual 2x PNG export "figma-exports/Welcome.png" (780×1800); no Figma MCP data
```

Labels: **Observed** = visible in `reference.png` or sampled from its pixels.
**Estimated** = measured by eye from the 2x export and converted to the 390
reference; check it during the visual comparison. There is no Figma layer data
for this frame, so exact font sizes, radii, shadows and spacing are estimates.

Code target: `welcome/presentation/screens/welcome_screen.dart`

## Layout (Observed; sizes Estimated)

1. Header (`green`, bottom radius ≈ 60, height ≈ 185): centred "NutriVision" 26 ExtraBold, "A little clarity. Every day." 13.
2. Illustration (food + people) ≈ 350×170.
3. "Eat well. Feel good." 30 Light darkGreen; **"Find your balance."** 30 ExtraBold; body 15 mutedGreen.
4. Three feature tiles (softGreen / yellow / peach, radius ≈ 16): icon + "Scan meals", "Find recipes", "Your goals".
5. Primary pill "Sign Up" (lime → circle); outline pill "Sign In" (→ in softGreen circle); "Your preferences. Your pace." 12.

## Token mapping (Observed by pixel sampling)

| Figma colour | Use | NutriVision token |
| --- | --- | --- |
| #F1E6B9 / #F2D7C8 / #E1E8D6 | feature tiles | `yellow` / `peach` / `softGreen` |

All other colours on this frame match the palette summary in
[`../../app/ui-design-all-screens/design-notes.md`](../../app/ui-design-all-screens/design-notes.md#7-manual-export-palette).

## Typography (Estimated, PlusJakartaSans via the theme)

| Role | Size / weight (390 ref) | Wrap in |
| --- | --- | --- |
| Tagline light | 30 Light | `font(30)` w300 |
| Tagline bold | 30 ExtraBold | `font(30)` |

## Assets

Welcome illustration (check `AppAssets`; likely already present).

## States, interactions and feedback

Static.

## Accessibility

Illustration decorative (exclude from semantics).

## Open questions

None.

## Implementation (2026-11-29)

Status: implemented. Measured against the 2x export (390×900):

| Element | Figma | Before | After |
| --- | --- | --- | --- |
| Header bottom | 185 | 209 | 184 |
| Title / subtitle centre | 77.5 / 120 | 116 / 147 | 79 / 120.5 |
| Illustration | 227–403 | 252–421 | 228–397 |
| "Eat well" / "Find your balance" | 467 / 516 | 480 / 520 | 466.5 / 515 |
| Tiles | 605–672 | 602–673 | 604–672 |
| Sign Up / Sign In pills | 718–770 / 780–832 | 752–808 / 820–875 | 718–769 / 780–831 |
| Footer centre | 849 | 893 (in home-indicator area) | 849 |

Changes: header height 141 + status bar, radius 60, title 25, subtitle 11.5
(measured; notes estimated 26/13); header via the new `AppGreenHeader`
alignment/size parameters. Figma gaps, body 13.5, tiles 68 high radius 16,
pills 52 high with 36 circles, footer 10.5 above the bottom safe area.
Accessibility: the pills are announced as buttons; at large text the body
copy and tile labels wrap instead of being cut off ("Find recipes" was
clipped to "Find"), tiles keep equal heights, and a minimum gap keeps the
actions off the tiles. Headline sizes are ExtraBold in Figma but render Bold
(the ExtraBold font file is not bundled).
