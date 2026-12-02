# Catalog Meal Plan Test Plan

## Scope

`generateAiPlan` (`InMemoryMealPlanRepository`) fills a draft from the real
recipe catalog through `CatalogPlanBuilder`
(`lib/features/meal_plan/data/services/`). No backend, Firebase, Supabase, or
`pubspec.yaml` change.

Rules: only allergy-safe recipes (and diet-matching ones when any match); each
slot takes the recipe closest to its share of the calorie target (breakfast
25%, lunch 35%, dinner 30%, snack 10%, renormalized for the pattern) with a
protein shortfall penalty and a small boost for foods the user listed; no
recipe repeats in the plan while the catalog has another for that slot; a slot
the catalog cannot fill is left out. There are no built-in meals: every planned
meal (default day, draft, or alternative) is a catalog recipe, and a draft is
labelled "Catalog N-day draft".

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

Executable tests: `test/features/catalog_meal_plan_test.dart` (cases 4, 5, and
7) and `meal_plan_catalog_links_test.dart` and the updated `meal_plan_test.dart`.
