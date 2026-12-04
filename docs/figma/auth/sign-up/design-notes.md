# Sign Up — design notes

```text
Figma file key: dEEUDD8LRXORixaknFbKe2
Node ID: 206:5632
Frame: Sign Up (390×900)
Fetched: 2026-11-29
Status: implemented
Source: manual 2x PNG export "figma-exports/Sign Up.png" (780×1800); no Figma MCP data
```

Labels: **Observed** = visible in `reference.png` or sampled from its pixels.
**Estimated** = measured by eye from the 2x export and converted to the 390
reference; check it during the visual comparison. There is no Figma layer data
for this frame, so exact font sizes, radii, shadows and spacing are estimates.

Code target: `auth/presentation/screens/sign_up_screen.dart` (uses `AppGreenHeader`)

## Layout (Observed; sizes Estimated)

1. Header (height ≈ 236): "← Back", eyebrow "YOUR ACCOUNT" (lime, 12 Bold, caps), **"A fresh start, for you."** 30 ExtraBold, subtitle.
2. Fields (label 14 Bold above; field `surfaceGreen` fill, `borderGreen` outline, radius ≈ 16, height ≈ 50):
   Name (person icon), Email (✓ when valid), Password (eye-off), helper "Use at least 8 characters with a letter and a number.", Confirm password.
3. "✓ Passwords match. You're ready to go." 13 Bold green.
4. Terms checkbox (filled green with lime ✓) + "I agree to the **Terms of Service** and **Privacy Policy**."
5. "Personal details come later, and they're optional." 12.
6. Primary pill "Create account" (lime →); "Already have an account? **Sign In**".

## Token mapping (Observed by pixel sampling)

| Figma colour | Use | NutriVision token |
| --- | --- | --- |
| #EDF0E1 | field fill | `AppColors.surfaceGreen` |
| #B7D45A | eyebrow, button label | `AppColors.lime` |

All other colours on this frame match the palette summary in
[`../../app/ui-design-all-screens/design-notes.md`](../../app/ui-design-all-screens/design-notes.md#7-manual-export-palette).

## Typography (Estimated, PlusJakartaSans via the theme)

| Role | Size / weight (390 ref) | Wrap in |
| --- | --- | --- |
| Back / context label | 14 Bold, cream | `AppResponsive.font(context, 14)` |
| Header title | 30 ExtraBold, cream | `AppResponsive.font(context, 30)` |
| Header subtitle | 14 Regular, cream ~80% | `AppResponsive.font(context, 14)` |
| Eyebrow | 12 Bold caps lime | `font(12)` |
| Field label | 14 Bold | `font(14)` |

## Assets

None.

## States, interactions and feedback

Validation messages inline; sign-up failure → `AppToast.error`.

## Accessibility

Password visibility toggles labelled; terms links tappable separately.

## Open questions

None.

## Implementation (2026-11-29)

Status: implemented. Same header, fields, link and footer changes as Sign In.
Field tops 283 / 372 / 461 / 572 (Figma 281 / 366 / 451 / 558; the
difference is the 1 pt taller field and label line height). Added the Figma
states: static password rule under the field (was shown only on focus, with
an icon), "✓ Passwords match. You’re ready to go." in dark green once the
confirmation matches ("Passwords must match." otherwise), a rounded 22 pt
terms box (green with a lime ✓ when ticked) with bold document names and
checkbox semantics, a check replacing the mail icon once the email is valid,
and the left-aligned "Personal details…" note below the terms. Validation,
toasts and the sign-up → onboarding transition are unchanged.
