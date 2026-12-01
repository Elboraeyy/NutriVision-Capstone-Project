# AI Plan Generate — design notes

```text
Figma file key: dEEUDD8LRXORixaknFbKe2
Node ID: 206:4892
Frame: AI Plan Generate (390×2777)
Fetched: 2026-11-29
Status: implemented
Source: manual 2x PNG export "figma-exports/AI Plan Generate.png" (780×5554); no Figma MCP data
```

Labels: **Observed** = visible in `reference.png` or sampled from its pixels.
**Estimated** = measured by eye from the 2x export and converted to the 390
reference; check it during the visual comparison. There is no Figma layer data
for this frame, so exact font sizes, radii, shadows and spacing are estimates.

Code target: `meal_plan/presentation/screens/ai_plan_generate_screen.dart`

## Layout (Observed; sizes Estimated)

1. Header (≈ 207): "← Back", **"Make room for good food."**, "AI Meal Plan Generator, Preview & Edit".
2. "Start with you" card (`surfaceGreen`) + "Draft inputs": Your goal dropdown (Eat Healthier) + targets helper; Start date dropdown; Plan duration chips (1 day ✓, 3 days, 7 days); Meals per day dropdown; Dietary preferences dropdown; Available foods search + chips (Oats, Berries, Salmon) + helper.
3. Allergy card (`peach`): ⓘ "Allergies", "Peanut allergy · Saved", body.
4. Primary pill "Generate draft plan" (lime ⟳); "Generated draft · Review meals and ingredients before approving."
5. "Make it your own" + "Fri, Oct 16"; four meal cards as in Edit Meal Plan with "Generate new meal" / "Replace from Discover".
6. "Draft daily totals" card; "Review ingredients before saving." + body; primary pill "Approve & save plan" (lime ✓); helper.

## Token mapping (Observed by pixel sampling)

| Figma colour | Use | NutriVision token |
| --- | --- | --- |
| #F2DDC3 ≈ peach | allergy card | `AppColors.peach` (Observed ≈, 8 ΔE) |

All other colours on this frame match the palette summary in
[`../../app/ui-design-all-screens/design-notes.md`](../../app/ui-design-all-screens/design-notes.md#7-manual-export-palette).

## Typography (Estimated, PlusJakartaSans via the theme)

| Role | Size / weight (390 ref) | Wrap in |
| --- | --- | --- |
| Back / context label | 14 Bold, cream | `AppResponsive.font(context, 14)` |
| Header title | 30 ExtraBold, cream | `AppResponsive.font(context, 30)` |
| Header subtitle | 14 Regular, cream ~80% | `AppResponsive.font(context, 14)` |

## Assets

Meal photos (existing).

## States, interactions and feedback

Generation loading/failure, empty available foods, approval success → `AppToast.success`.

## Accessibility

Very long scroll; keep section headings as semantic headers.

## Open questions

Figma typos: "Est. 450 kca" (breakfast card) and "Add available foodsd" (search hint) — use the corrected text. Should this 2,777-high page be split into steps?

## Update 2026-11-29 · owner UI review fixes

Start date now opens a calendar (matching the dropdown in this frame), and
multi-day drafts show day pills under "Make it your own". See
`agents/tests/features/ai_plan_generate.md`.
