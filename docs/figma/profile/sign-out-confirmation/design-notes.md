# Sign out confirmation dialog — design notes

```text
Figma file key: dEEUDD8LRXORixaknFbKe2
Node ID: 206:8432
Frame: Conditional dialog · Sign out confirmation (390×304)
Fetched: 2026-11-29
Status: implemented
Source: manual 2x PNG export "figma-exports/Conditional dialog · Sign out confirmation.png" (780×608); no Figma MCP data
```

Labels: **Observed** = visible in `reference.png` or sampled from its pixels.
**Estimated** = measured by eye from the 2x export and converted to the 390
reference; check it during the visual comparison. There is no Figma layer data
for this frame, so exact font sizes, radii, shadows and spacing are estimates.

Code target: `profile/presentation/widgets/sign_out_dialog.dart`

## Layout (Observed; sizes Estimated)
Transparent frame (Observed alpha 0 at corners) containing a cream dialog ≈ 320 wide, radius ≈ 32 (re-measured in the visual comparison; first estimate 24), centred: "Sign out?" 20 ExtraBold + close ✕ in a surfaceGreen circle; body 14 mutedGreen "You'll be signed out of your NutriVision account. Your data and preferences will be saved."; full-width red pill "Sign out" (white 16 Bold); surfaceGreen pill "Cancel" (darkGreen).

## Token mapping (Observed by pixel sampling)

| Figma colour | Use | NutriVision token |
| --- | --- | --- |
| #C0392B | Sign out button | **new token proposal** vs `AppColors.errorRed` #C64F45 (recommend `errorRed`) |
| #EDF0E1 | Cancel, close circle | `AppColors.surfaceGreen` |

All other colours on this frame match the palette summary in
[`../../app/ui-design-all-screens/design-notes.md`](../../app/ui-design-all-screens/design-notes.md#7-manual-export-palette).

## Typography (Estimated, PlusJakartaSans via the theme)

| Role | Size / weight (390 ref) | Wrap in |
| --- | --- | --- |
| Title | 20 ExtraBold | `font(20)` |
| Body | 14 Regular | `font(14)` |

## Assets

None.

## States, interactions and feedback

Sign out success navigates to welcome (existing Bloc).

## Accessibility

Dialog semantics, close labelled.

## Open questions

Same red question as Profile.
