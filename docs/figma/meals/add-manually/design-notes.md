# Add Manually — design notes

```text
Figma file key: dEEUDD8LRXORixaknFbKe2
Node ID: 206:7112
Frame: Add Manually (390×844)
Fetched: 2026-11-29
Status: implemented
Source: manual 2x PNG export "figma-exports/Add Manually.png" (780×1688); no Figma MCP data
```

Labels: **Observed** = visible in `reference.png` or sampled from its pixels.
**Estimated** = measured by eye from the 2x export and converted to the 390
reference; check it during the visual comparison. There is no Figma layer data
for this frame, so exact font sizes, radii, shadows and spacing are estimates.

Code target: `meals/presentation/screens/add_food_entry_screen.dart` (route `food-entry`, aligned by b29ac71)

## Layout (Observed; sizes Estimated)

1. Flow header: "← Home", **"Your food entry"**, "Add or edit food · Not saved yet".
2. "Find your food" 20 ExtraBold; white search field (radius pill, `borderGreen` outline) "Grilled chicken" with ✕.
3. Segmented control (`surfaceGreen` track): "Meals" (selected, green fill, cream text) | "Favorites".
4. "Food database · Estimates per 100 g" 12 mutedGreen.
5. Result rows (radius ≈ 16): selected row `softGreen` with green outline + ☆ circle + filled green ✓;
   unselected row white with ☆ + "+" circle. Name 15 ExtraBold, "Skinless · 165 kcal · 31 g protein" 12.
6. "Wednesday, Oct 14" 15 Bold; "Meal" dropdown "Lunch ⌄" | "Time eaten" "12:30 PM ⌄" (outlined, white).
7. Primary pill "Edit entry" (lime ↗); "Saved entries update Diary, Home and Progress."

## Token mapping (Observed by pixel sampling)

| Figma colour | Use | NutriVision token |
| --- | --- | --- |
| #FFFFFF | search field, result rows, dropdowns | `Colors.white` (used elsewhere in project; Observed) |
| #E1E8D6 | selected row | `AppColors.softGreen` |

All other colours on this frame match the palette summary in
[`../../app/ui-design-all-screens/design-notes.md`](../../app/ui-design-all-screens/design-notes.md#7-manual-export-palette).

## Typography (Estimated, PlusJakartaSans via the theme)

| Role | Size / weight (390 ref) | Wrap in |
| --- | --- | --- |
| Back / context label | 14 Bold, cream | `AppResponsive.font(context, 14)` |
| Header title | 30 ExtraBold, cream | `AppResponsive.font(context, 30)` |
| Header subtitle | 14 Regular, cream ~80% | `AppResponsive.font(context, 14)` |
| Section | 20 ExtraBold | `font(20)` |
| Row title | 15 ExtraBold | `font(15)` |

## Assets

None (Material icons).

## States, interactions and feedback

Search empty / no results / loading not shown — needed. Favourite toggle visible in UI (no toast).

## Accessibility

Selected state shown by outline + check icon, not colour alone (Observed).

## Open questions

Primary CTA reads "Edit entry" on an add screen. **Decided (owner,
2026-11-29):** keep "Save entry to diary" (log) and "Add to meal review"
(draft).

## Implementation (2026-11-29)

- Sections live in `widgets/add_food_entry_widgets.dart`; the screen keeps
  state and the save flow only (1,005 → 603 lines).
- Header: shared `AppFlowHeader` with body height 140 (the 184 flow header,
  like Meal Details). Log: "Home" / "Your food entry"; draft: "Back" /
  "Add food to meal".
- "Find your food" 20 ExtraBold; white pill search (`borderGreen`, ✕ clear);
  Meals | Favorites tabs on `softGreen` with a `green` selected pill and cream
  label; caption 13.
- Result rows: radius 18; selected `softGreen` + `green` 1.5 outline + filled
  ✓; unselected white + `borderGreen` + cream "+" circle; outlined 44 star
  button (filled star when favourite, no hard-coded gold). Subtitle shows
  category · kcal · protein **per 100 g**, matching the caption (previously
  the default portion). Results are inline (no nested 240 px scroll); more
  than five collapse behind "Show all N results".
- Portion card (kept by owner decision, not in Figma): `surfaceGreen`, labels
  above white fields, live kcal and macros, allergen notice.
- Date 15 Bold; "Meal" and "Time eaten" labels above white outlined fields
  (radius 16). Dropdown text is based on the theme so it keeps the app font.
- Primary action reuses `AppPrimaryPillButton`; footnote 13, left aligned.
- Save (log mode): each entry gets its own id (a second save in one visit no
  longer replaces the first); the action is disabled while saving; the
  meal-saved sheet opens only after the save succeeds; a failure shows an
  `AppToast` error and allows a retry.

**Intentional differences:** catalog names and values (for example "Grilled
chicken", "Protein · 165 kcal") replace the Figma sample rows; the portion
card and "Create custom food" are extra; the CTA label differs as decided.
At 1.3 text scale the Amount field is a few px taller than the Unit dropdown.

**Repaired on 2026-12-01:** the screen reads foods and favorites through
`FoodCatalogBloc` instead of `NutritionRepository` (was deferred violation
#1); the layout is unchanged.

Renders: `build/visual_review/meals/add-manually/after/` (320×568, 390×844,
430×932 at text scale 1.0 and 1.3, top and end, plus 390×1300 log and draft).
Baseline: `.../before/`. No overflow. Shared sections are within ≈ 2–10 px of
the reference; the extra portion card shifts the date block down.

## Update 2026-11-29 · owner UI review fixes

"Show all N results" now opens a separate results screen and only three
results show inline; "Create custom food" is limited to Meals. See
`agents/tests/features/add_food_entry.md`.


## Update 2026-11-30 · add-meal flow order (owner manual test, issue 6)

Owner reference: a screenshot of the four Figma frames side by side (Add
Manually → Edit Entry → Meal Details → Popup Confirmation). It supersedes the
cached frames for the buttons and the flow order:

- Add Manually primary action is **Edit entry**: it starts a manual draft
  (`MealManualDraftStarted` with the chosen meal/time, then
  `MealDraftFoodAdded` with the selected food and portion) and opens Make it
  your meal (`meal-review?mode=manual`). Nothing is saved here.
- Make it your meal (scan and manual) primary action is **Review meal
  details** (arrow icon): it validates the draft (at least one food, a
  portion above zero) and opens Meal details (`meal-details?mode=review`).
  Editing a diary meal keeps **Update meal**, which saves in place.
- Analyzing → "Continue to review" opens Make it your meal
  (`meal-review?mode=scan`) instead of Meal details.
- Meal details in review (`mode=review`, or `mode=scan`) shows the draft
  without the status chip, with **Confirm & save** (check) and **Delete
  meal**. Delete asks for confirmation, discards the draft, returns Home and
  shows an info toast; nothing reaches the diary. Confirm & save shows the
  "Meal saved to diary" sheet once.
- Owner decision: keep the extra controls not in the screenshot (portion
  card, "Show all results", "Create custom food", unit menu, portion
  warning card).

## Confirm next to Edit entry (owner request, 2026-12-03)

The action row now holds two buttons: a light **Edit entry** (unchanged: it
starts a manual draft and opens Make it your meal) and the main **Confirm**
(green pill, lime check). Confirm saves the selected food at the entered
portion, meal, and time straight to the diary through the same draft save as
Meal details (`MealManualDraftStarted`, `MealDraftFoodAdded`,
`MealDraftConfirmed`), then shows the "Meal saved to diary" sheet. It is
disabled while saving, so a double tap logs the food once; a failed save shows
"Couldn’t save this food. Try again." and stays on the screen. No food or an
amount of 0 shows the same warnings as Edit entry.

Executable tests: `test/features/add_food_entry_test.dart`, group Confirm
(saved once and the sheet shown, a failed save retried, the amount check; all
failed first: there was no Confirm button).
