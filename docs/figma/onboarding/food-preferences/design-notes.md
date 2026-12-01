# Food Preferences — design notes

```text
Figma file key: dEEUDD8LRXORixaknFbKe2
Node ID: 206:5440
Frame: Food Preferences (390×960)
Fetched: 2026-11-29
Status: implemented
Source: manual 2x PNG export "figma-exports/Food Preferences.png" (780×1920); no Figma MCP data
```

Labels: **Observed** = visible in `reference.png` or sampled from its pixels.
**Estimated** = measured by eye from the 2x export and converted to the 390
reference; check it during the visual comparison. There is no Figma layer data
for this frame, so exact font sizes, radii, shadows and spacing are estimates.

Code target: `onboarding/presentation/screens/food_preferences_screen.dart`

## Layout (Observed; sizes Estimated)
Header "STEP 2 OF 3" (3 of 5 segments lime), **"Food preferences"**, "A few favorites help us make this feel like you." Sections "Dietary pattern" (single choice chips: No preference, Flexitarian ✓, Vegetarian, Vegan, Pescatarian) and "Favorite foods" (multi chips: Oats ✓, Berries ✓, Salmon ✓, Rice, Lentils). Selected chip: `green` fill, cream text, lime ✓; unselected: `surfaceGreen`-ish fill, `borderGreen` outline. Bottom: "Optional. Skipping never clears allergy restrictions.", primary "Continue", text button "Skip food preferences".

## Token mapping (Observed by pixel sampling)

| Figma colour | Use | NutriVision token |
| --- | --- | --- |
| #2A5240 | selected chip | `AppColors.green` |
| #B9C8A6 | chip outline | `AppColors.borderGreen` |

All other colours on this frame match the palette summary in
[`../../app/ui-design-all-screens/design-notes.md`](../../app/ui-design-all-screens/design-notes.md#7-manual-export-palette).

## Typography (Estimated, PlusJakartaSans via the theme)

| Role | Size / weight (390 ref) | Wrap in |
| --- | --- | --- |
| Back / context label | 14 Bold, cream | `AppResponsive.font(context, 14)` |
| Header title | 30 ExtraBold, cream | `AppResponsive.font(context, 30)` |
| Header subtitle | 14 Regular, cream ~80% | `AppResponsive.font(context, 14)` |
| Section | 18 ExtraBold | `font(18)` |
| Chip | 14 SemiBold | `font(14)` |

## Assets

None.

## States, interactions and feedback

Skip keeps allergies untouched (Observed copy).

## Accessibility

Chips are toggle buttons with selected semantics.

## Open questions

"You can add your own" foods is mentioned but no add control is drawn.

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

Food preferences: section titles 15, chips 35 high (were 38) with 12 text,
`surfaceGreen` fill and `borderGreen` outline; selected chips green with a
lime check and cream bold text; chips announce their selected state. Rows at
311 / 355 / 461 / 505 (Figma 309 / 352 / 454 / 497). The existing "Add
custom food" action (not in the frame; the subtitle says "You can add your
own") is restyled as a matching chip with a "+" icon. "Skip food
preferences" is a 44 pt button directly below Continue (Figma 906.5, measured
903.6).
