# Catalog Meal Plan Test Plan

## Scope

`generateAiPlan` (`InMemoryMealPlanRepository`) fills a draft from the real
recipe catalog through `CatalogPlanBuilder`
(`lib/features/meal_plan/data/services/`). No backend, Firebase, Supabase, or
`pubspec.yaml` change.

Rules: only allergy-safe recipes (and diet-matching ones when any match). Each
slot ranks its recipes by its share of the calorie target (breakfast 25%,
lunch 35%, dinner 30%, snack 10%, renormalized for the pattern) with a protein
shortfall penalty and a small boost for foods the user listed. Since
2026-12-03 (owner request: a 2,070 kcal target gave 1,840 kcal with carbs far
over) the day is chosen as one combination (`CatalogPlanBuilder.pickDay`): the
leading six candidates of every slot are combined and the day whose total is
closest to the calorie target (weighted 3x), then protein, carbs, and fat, is
taken; over and under both count, and near-equal best days rotate with the
day index. Recipes are fixed portions, so the day is the closest combination,
not an exact match. No recipe repeats in the plan, or twice in one day, while
the catalog has another for that slot; a slot the catalog cannot fill is left
out. `pick` (one slot) still serves the meal alternatives. There are no
built-in meals: every planned meal (default day, draft, or alternative) is a
catalog recipe, and a draft is labelled "Catalog N-day draft".

## Verification cases

1. The recipe closest to the slot's calorie share is chosen.
2. Recipes for other slots are never considered; no match gives no pick.
3. A used recipe is skipped while others exist, reused only if it is the only
   one.
4. Every planned meal has a recipe id from the catalog (so its link opens).
5. A multi-day draft repeats no recipe while the catalog allows.
6. A recipe with the user's allergen is never planned.
7. Without a catalog the day is empty, the draft fails, and no alternative is
   offered (nothing is made up).
8. The day as a whole approaches the calorie, protein, carbs, and fat targets
   where picking each meal on its own would not (failed first: 280 g carbs
   for a 200 g target).
9. Even when every recipe was used on earlier days, one day does not repeat a
   recipe while another fits (failed first with one fallback per slot).

Executable tests: `test/features/catalog_meal_plan_test.dart` (cases 1 to 5
and 7 to 9), `meal_plan_catalog_links_test.dart`, and `meal_plan_test.dart`.

## Portions (audit improvement, 2026-12-03)

Catalog recipes are fixed portions, so a day of small recipes stayed far under
the target (one serving each of the test catalog gave 1,470 of 2,100 kcal).
`pickDay` now scores every combination with its best portions: 0.5, 1, 1.5,
or 2 servings per meal, with a small cost for anything but one serving (one
serving wins unless another portion brings the day clearly closer). A planned
meal stores `servings` (only when not 1; older plans read as 1 serving), its
calories and macros are scaled, the row shows "1.5 servings" (or "½ serving",
"2 servings"), and logging it records the scaled totals. Macros are parsed
once per recipe, so a 7-day plan from 200 recipes takes about 160 ms in tests.
No Firestore rules change: meal entries are not field-checked.

Executable tests: `test/features/catalog_meal_plan_test.dart`, group portions
(a small catalog reaches 2,100 ± 105 kcal with scaled macros; one serving
stays when it fits; servings survive saving and default to one; failed
first: no servings), and `test/features/meal_plan_row_style_test.dart` (the
row shows the portion; failed first).
