# Sign In — design notes

```text
Figma file key: dEEUDD8LRXORixaknFbKe2
Node ID: 206:5590
Frame: Sign In (390×900)
Fetched: 2026-11-29
Status: implemented
Source: manual 2x PNG export "figma-exports/Sign In.png" (780×1800); no Figma MCP data
```

Labels: **Observed** = visible in `reference.png` or sampled from its pixels.
**Estimated** = measured by eye from the 2x export and converted to the 390
reference; check it during the visual comparison. There is no Figma layer data
for this frame, so exact font sizes, radii, shadows and spacing are estimates.

Code target: `auth/presentation/screens/sign_in_screen.dart` (uses `AppGreenHeader`)

## Layout (Observed; sizes Estimated)
Same header family as Sign Up: "YOUR ACCOUNT", **"Good to see you again."**, "Your food, your goals, your everyday balance." Email field (mail icon), Password (eye-off), right-aligned "Forgot password?" 14 Bold. Empty space; bottom primary pill "Sign In" + "New to NutriVision? **Sign Up**".

## Token mapping (Observed by pixel sampling)

| Figma colour | Use | NutriVision token |
| --- | --- | --- |
| #EDF0E1 | field fill | `AppColors.surfaceGreen` |

All other colours on this frame match the palette summary in
[`../../app/ui-design-all-screens/design-notes.md`](../../app/ui-design-all-screens/design-notes.md#7-manual-export-palette).

## Typography (Estimated, PlusJakartaSans via the theme)

| Role | Size / weight (390 ref) | Wrap in |
| --- | --- | --- |
| Back / context label | 14 Bold, cream | `AppResponsive.font(context, 14)` |
| Header title | 30 ExtraBold, cream | `AppResponsive.font(context, 30)` |
| Header subtitle | 14 Regular, cream ~80% | `AppResponsive.font(context, 14)` |

## Assets

None.

## States, interactions and feedback

Sign-in failure → `AppToast.error`; "Forgot password?" currently has no flow → `AppToast.info` (unavailable action).

## Accessibility

Fields labelled.

## Open questions

None.

## Implementation (2026-11-29)

Status: implemented. Measured against the 2x export (390×900): header bottom
236 (was 209), Back 67.5, eyebrow 99.5, title 135, subtitle 170 (Figma 66 /
99 / 134 / 169), left-aligned (was centred). Fields 50 high (was 47) with 12
bold labels; "Forgot password?" 14 bold dark green at 455 (Figma 450); footer
centre 845 (Figma 846).

Changes: shared `AuthHeader` (on `AppGreenHeader`), `AppTextField` restyled
(only used by the auth screens), `AuthLinkText` / `AuthFooterLink` replace
`AuthUnderlinedText`, whose red underlined 'serif' text did not use the theme
font. The footer is one 44 pt button. Hints use the Figma sample values.
The existing reset-password dialog behind "Forgot password?" is kept (the
note above predates it). Known difference: the shared `AppActionButton` is
58 high (Figma 52); it is shared with approved screens, so it is unchanged.
At large text the header caps its text scale at 1.15 and scales the text
block down if it would not fit the fixed header; the block always starts
below the back row.
