# Allergies — design notes

```text
Figma file key: dEEUDD8LRXORixaknFbKe2
Node ID: 206:5372
Frame: Allergies (390×960)
Fetched: 2026-11-29
Status: implemented
Source: manual 2x PNG export "figma-exports/Allergies.png" (780×1920); no Figma MCP data
```

Labels: **Observed** = visible in `reference.png` or sampled from its pixels.
**Estimated** = measured by eye from the 2x export and converted to the 390
reference; check it during the visual comparison. There is no Figma layer data
for this frame, so exact font sizes, radii, shadows and spacing are estimates.

Code target: `onboarding/presentation/screens/allergies_screen.dart`

## Layout (Observed; sizes Estimated)
Header "STEP 3 OF 3" (4 of 5 segments lime), **"Allergies"**, "Tell us what to leave out. These aren't food dislikes." "Common allergens" chips (Peanuts ✓, Tree nuts, Milk, Eggs, Wheat, Soy, Fish, Shellfish, Sesame) + "None" chip with helper "Choosing None clears the allergen selections above." Yellow info card (shield icon) "Always check before eating" + body. Bottom "Saved: peanut allergy · exclude alcohol" and primary "Save & go to Home".

## Token mapping (Observed by pixel sampling)

| Figma colour | Use | NutriVision token |
| --- | --- | --- |
| #F1E6B9 | info card | `AppColors.yellow` |

All other colours on this frame match the palette summary in
[`../../app/ui-design-all-screens/design-notes.md`](../../app/ui-design-all-screens/design-notes.md#7-manual-export-palette).

## Typography (Estimated, PlusJakartaSans via the theme)

| Role | Size / weight (390 ref) | Wrap in |
| --- | --- | --- |
| Back / context label | 14 Bold, cream | `AppResponsive.font(context, 14)` |
| Header title | 30 ExtraBold, cream | `AppResponsive.font(context, 30)` |
| Header subtitle | 14 Regular, cream ~80% | `AppResponsive.font(context, 14)` |

## Assets

Shield icon (Material `shield_outlined`).

## States, interactions and feedback

Save success navigates Home; failure → `AppToast.error`.

## Accessibility

Chips toggle semantics.

## Open questions

Progress bar shows 4 of 5 segments on the last step ("3 OF 3") — confirm.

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

Allergies: chips wrap as in Figma (Sesame on row 2); "None" sits on its own
row with "Choosing None clears the allergen selections above." beside it.
Safety card (yellow, radius 26) with a shield-check icon, 13.5 title and a
12.5 dark green body; the hard line breaks that made the body wrap raggedly
were removed. Card top 455 (Figma 456). The status line is left aligned. The
action stays "Continue to daily targets" (Figma "Save & go to Home", which
belongs to the 3-step version of the flow); the save-draft event and the
next route are unchanged.
