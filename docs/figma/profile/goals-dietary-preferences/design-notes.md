# Goals & Dietary Preferences — design notes

```text
Figma file key: dEEUDD8LRXORixaknFbKe2
Node ID: 206:5938
Frame: Goals & Dietary Preferences (390×1646)
Fetched: 2026-11-29
Status: implemented
Source: manual 2x PNG export "figma-exports/Goals & Dietary Preferences.png" (780×3292); no Figma MCP data
```

Labels: **Observed** = visible in `reference.png` or sampled from its pixels.
**Estimated** = measured by eye from the 2x export and converted to the 390
reference; check it during the visual comparison. There is no Figma layer data
for this frame, so exact font sizes, radii, shadows and spacing are estimates.

Code target: `profile/presentation/screens/goals_preferences_screen.dart`

## Layout (Observed; sizes Estimated)
Header "← Profile & Settings", **"Goals & dietary preferences."**, "Shape your targets and food choices." Cards: "Your goal" (target icon, "Eat Healthier", ✎); "Allergies" (softGreen; "Peanuts" chip; caution text; outline pill "Edit allergies ›"); "Your daily targets" (text; rows Calories 2,000 kcal / Protein 120 g / Carbohydrates 245 g (yellow) / Fat 60 g (peach) / Water 2,000 ml as editable pills with ✎); "Dietary pattern" (Flexitarian ⌄); "Food preferences" (Excluded ingredients: Alcohol; Foods you like: Oats, Berries, Salmon; ✎). Primary "Save changes" (lime ✓), outline "Cancel", "Current saved settings · Save only after editing". Bottom nav (Profile).

## Token mapping (Observed by pixel sampling)

| Figma colour | Use | NutriVision token |
| --- | --- | --- |
| #F1E6B9 / #F2D7C8 | Carbs / Fat target pills | `yellow` / `peach` |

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

Validation (non-positive targets) → `AppToast.warning`; save → success/error.

## Accessibility

Target fields labelled with units.

## Open questions

None.
