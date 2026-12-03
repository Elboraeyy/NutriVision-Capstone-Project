# Meal Plan — design notes

```text
Figma file key: dEEUDD8LRXORixaknFbKe2
Node ID: 206:5249
Frame: Meal Plan (390×1169)
Fetched: 2026-11-29
Status: implemented
Source: manual 2x PNG export "figma-exports/Meal Plan.png" (836×2344); no Figma MCP data
```

Labels: **Observed** = visible in `reference.png` or sampled from its pixels.
**Estimated** = measured by eye from the 2x export and converted to the 390
reference; check it during the visual comparison. There is no Figma layer data
for this frame, so exact font sizes, radii, shadows and spacing are estimates.

Code target: `meal_plan/presentation/screens/meal_plan_screen.dart` (tab root, route `meal-plan`)

## Layout (Observed; sizes Estimated)

Export offset: the PNG is 418×1172 at 1x because a shadow bleeds outside the frame; the frame
starts at x = 14 (Observed opaque columns 28…807 at 2x). Subtract 14 from x when measuring.

1. Header (≈ 207): "NutriVision" 15 Bold, **"Your week, well planned."** (2 lines), "A little planning. More room to enjoy."
2. Date switcher (as in View In Diary): "Wednesday, Oct 14 / Today".
3. Primary pill "Generate plan" (lime ↗).
4. "Planned nutrition" card: "1,795" 32 ExtraBold, "kcal / 2,000 target", macro tiles with bars, note "Estimates for planned portions…".
5. "Thursday, Oct 15" 20 ExtraBold + "Edit plan ↗"; "4 planned meals · Not logged".
6. Planned meal rows (peach / yellow / surfaceGreen / softGreen rotation, radius ≈ 28): photo ≈ 68, "Breakfast · 8:00 AM", name 16 ExtraBold, "Est. 450 kcal".
7. Floating bottom navigation with "Meal Plan" selected.

## Token mapping (Observed by pixel sampling)

| Figma colour | Use | NutriVision token |
| --- | --- | --- |
| #F2D7C8 / #F1E6B9 / #EDF0E1 | meal rows | `peach` / `yellow` / `surfaceGreen` |

All other colours on this frame match the palette summary in
[`../../app/ui-design-all-screens/design-notes.md`](../../app/ui-design-all-screens/design-notes.md#7-manual-export-palette).

## Typography (Estimated, PlusJakartaSans via the theme)

| Role | Size / weight (390 ref) | Wrap in |
| --- | --- | --- |
| Back / context label | 14 Bold, cream | `AppResponsive.font(context, 14)` |
| Header title | 30 ExtraBold, cream | `AppResponsive.font(context, 30)` |
| Header subtitle | 14 Regular, cream ~80% | `AppResponsive.font(context, 14)` |
| Planned kcal | 32 ExtraBold | `font(32)` |

## Assets

Four meal photos (existing recipe images).

## States, interactions and feedback

Empty plan state not shown — needed.

## Accessibility

Meal rows are buttons.

## Open questions

Date switcher shows Oct 14 but the list header shows Thursday, Oct 15.
**Decided (owner, 2026-11-29):** the list follows the selected date. Is
`WeeklyMealPlanScreen` meant to follow this frame? (Still open; it is reached
from the "Weekly Meal Plan" link.)

## Implementation (2026-11-29)

- Header: new `MealPlanTabHeader` (body height 160 = the 207 Figma header):
  "NutriVision" 15 Bold, title 30 ExtraBold wrapping at the Figma width,
  subtitle 14 `softGreen`; the text block scales down instead of clipping.
- One scrolling body (the nutrition card no longer floats over the header):
  reused `AppDateSwitcher`; "Generate plan" with `AppPrimaryPillButton`;
  `PlannedNutritionCard`; day header 20 ExtraBold + "Edit plan ↗" and the
  planned/logged summary; `PlannedMealRow`s; `WeeklyMealPlanLink`.
- `PlannedNutritionCard` (shared): `surfaceGreen`, radius 30, title 20,
  calories 36 ExtraBold with "kcal / target" on the right, macro tiles
  `softGreen` / `yellow` / `peach` with `darkGreen` bars, note at the bottom.
  "Daily estimate" chip and five hard-coded colours removed.
- `PlannedMealRow`: radius 28, one colour for every row
  (`plannedMealCardColor`, `surfaceGreen`; owner request 2026-12-03); an
  eaten meal turns `green` with cream text, like a chosen goal; 68 photo (radius 20, icon fallback), slot · time
  13, name 16 ExtraBold, "Est. N kcal" 14 SemiBold, "Log meal" pill or
  "Logged" chip.
- Empty day state; spinner while loading.
- "Log meal": success toast only after the save succeeds; actions disabled
  while saving; failure shows an error and allows a retry. Bloc message toasts
  fire once per new message.

**Intentional differences:** "Log meal" pills and the "Weekly Meal Plan" link
(owner decision); real plan data and dates; photos load from the plan's image
URLs with an icon fallback (no local images).

Renders: `build/visual_review/meal_plan/meal-plan/after/` (320×568, 390×844,
430×932 at text scale 1.0 and 1.3, top and end, plus 390×1169 full length).
Baseline: `.../before/`. No overflow. Sections are within ≈ 5–15 px of the
reference at 390.

**Follow-up for Edit Meal Plan:** done (2026-11-29); its nutrition card now
scrolls with the content too.

## Update 2026-11-29 · owner UI review fixes

"Log meal" pills became a check action, the date opens a calendar, meal rows
open Meal Details, and the "Weekly Meal Plan" link and screen were removed.
See `agents/tests/features/meal_plan.md`.
