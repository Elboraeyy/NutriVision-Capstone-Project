# Your Goal — design notes

```text
Figma file key: dEEUDD8LRXORixaknFbKe2
Node ID: 206:5513
Frame: Your Goal (390×900)
Fetched: 2026-11-29
Status: implemented
Source: manual 2x PNG export "figma-exports/Your Goal.png" (780×1800); no Figma MCP data
```

Labels: **Observed** = visible in `reference.png` or sampled from its pixels.
**Estimated** = measured by eye from the 2x export and converted to the 390
reference; check it during the visual comparison. There is no Figma layer data
for this frame, so exact font sizes, radii, shadows and spacing are estimates.

Code target: `onboarding/presentation/screens/goal_screen.dart`

## Layout (Observed; sizes Estimated)

1. Header (≈ 236): "← Back", "STEP 1 OF 3" lime + 5-segment progress (1 lime, 4 dim), **"Your goal"**, "What would you like to focus on? Choose one."
2. Five option cards (`surfaceGreen`, radius ≈ 28, height ≈ 76): 44 rounded-square icon tile (softGreen / yellow / peach), title 16 ExtraBold, subtitle 12, radio circle.
   Selected ("Eat Healthier"): `green` card, lime icon tile, cream text, lime check radio.
3. Helper "A starting point, not a strict rule…"; "You can change your goal anytime in your profile."; primary pill "Continue".

## Token mapping (Observed by pixel sampling)

| Figma colour | Use | NutriVision token |
| --- | --- | --- |
| #2A5240 | selected card | `AppColors.green` |

All other colours on this frame match the palette summary in
[`../../app/ui-design-all-screens/design-notes.md`](../../app/ui-design-all-screens/design-notes.md#7-manual-export-palette).

## Typography (Estimated, PlusJakartaSans via the theme)

| Role | Size / weight (390 ref) | Wrap in |
| --- | --- | --- |
| Back / context label | 14 Bold, cream | `AppResponsive.font(context, 14)` |
| Header title | 30 ExtraBold, cream | `AppResponsive.font(context, 30)` |
| Header subtitle | 14 Regular, cream ~80% | `AppResponsive.font(context, 14)` |
| Option title | 16 ExtraBold | `font(16)` |

## Assets

Icons (trend down, equals, trend up, dumbbell, sprout) → Material icons.

## States, interactions and feedback

Continue disabled until a choice (Inferred).

## Accessibility

Radio semantics; selection shown by fill + check icon.

## Open questions

Progress shows 5 segments but the text says "STEP 1 OF 3" — confirm segment count.

## Implementation (2026-11-29)

Status: implemented.

Shared decisions for the three onboarding frames:

- **Step count.** Figma says "STEP n OF 3" but draws a 5-segment bar whose
  lit segments (1, 3, 4) match the app's existing 5-step flow (Goal →
  Your profile → Food preferences → Allergies → Daily targets). The app keeps
  "STEP n OF 5" and its flow; no steps were removed or added.
- **Header.** `OnboardingHeader` now uses the shared `AppGreenHeader` (as the
  auth screens): 192 + status bar, back row, "STEP n OF 5" with the progress
  bar beside it (new `eyebrowTrailing` slot), left-aligned title 29 and
  subtitle 12.5. Was: centred title, step row at the bottom of a 165 header.
  Measured: eyebrow 99.5, title 135, header bottom 235 (Figma 99 / 134 / 236).
  The progress bar is announced as "Step n of 5".
- **Body.** 20 side margins, content 24 below the header, bottom kept above
  the home indicator (the old trailing sliver padding was ignored by
  `SliverFillRemaining`). Body copy 11.5, line height 1.45, left-aligned.
- `AppActionButton` stays 58 high (Figma 52) because approved screens share
  it. Headline weights render Bold (ExtraBold font not bundled).

Your goal: cards 76 high (measured 260–336, Figma 260–336; was 58),
`surfaceGreen`, radius 28, 44 rounded-square icon tiles (were 38 circles),
title 15 ExtraBold-style, subtitle 11 (measured; notes estimated 16/12),
20 radio ring; selected card green with lime tile, cream title and a lime
check in a lime ring; cards announce button + selected state. "Maintain" uses
an equals icon and "Eat healthier" the existing sprout asset, as in Figma;
the unselected sprout tile is soft green (was lime). Helper texts left
aligned; the hard line break in the first helper was removed. The goal value
stays "Eat healthier" (Figma "Eat Healthier") because it is stored and
matched by the nutrition calculator, meal plan and profile screens.
