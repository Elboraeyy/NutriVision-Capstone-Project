# Supabase Meal Catalog Test Plan

## Scope

Phase 1 backend integration: Supabase foundation and the meal catalog behind
the existing `RecommendationsRepository` contract.

- `lib/core/config/supabase_config.dart`: `SUPABASE_URL` /
  `SUPABASE_ANON_KEY` from `--dart-define`, validated at startup.
- `lib/main.dart`: `Supabase.initialize` and production selection of
  `SupabaseMealCatalogRemoteDataSource`.
- `lib/app/app.dart`: `SupabaseRecommendationsRepository` when a catalog data
  source is given, otherwise `InMemoryRecommendationsRepository` (tests).
- Recommendations data layer: DTOs for `meals`, `ingredients`,
  `preparation_steps`, `tags`, `meal_tags`; `MealRecipeMapper`; remote data
  source; Supabase repository.
- `Recipe` gains optional `cuisine`, `tags`, `servings`,
  `isNutritionEstimate`.
- UI: empty step titles and empty time/difficulty lines are hidden; recipe
  photos show a soft-green placeholder while loading. Layout and navigation
  are unchanged.
- Home: an unreachable catalog hides only the suggestion card.

Out of scope: auth, user data, food search, meal-plan backend, Gemini, SQL.

## Verification Cases

1. DTOs parse every column and embedded relation; numerics accept numbers and
   numeric strings; blanks and nulls become null; missing `id`/`name` throw
   and the row is skipped.
2. The mapper keeps database ids, uses `image_url` directly, rounds macros to
   whole grams, keeps ingredient names verbatim, drops `as listed`, orders
   steps by `step_number`, and keeps category, cuisine, and tags distinct.
3. No prep/cook time, difficulty, allergens, or default meal types are
   invented.
4. The repository maps 50 meals, never includes the six sample recipes,
   returns empty lists for an empty catalog, fetches once, deduplicates ids,
   throws `MealCatalogException` on remote errors, and retries afterwards.
5. Saved recipes persist locally by catalog id.
6. `RecommendationsBloc` reaches success with catalog data, and failure with
   a user-safe message, then recovers on "Try again".
7. The Home dashboard suggests a catalog recipe and still loads when the
   catalog is down.
8. `NutriVisionApp(mealCatalogDataSource: …)` selects the Supabase repository;
   `NutriVisionApp()` keeps the in-memory one.
9. Existing recommendation, discover, search, details, home, and full-flow
   tests still pass with the in-memory repository.

Executable tests: `test/features/recommendations_catalog_test.dart`.

## Manual check (needs real credentials)

Run with `--dart-define` values (see `README.md`), open Discover, Recipe
Search, a recipe's details, and Home; confirm 50 catalog recipes, network
photos, and the icon fallback for a broken URL.
