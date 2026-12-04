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

## Security check: the catalog is read-only (owner, Supabase dashboard)

The anon key ships inside the app, so anyone can call the Supabase REST API
with it. Row Level Security (RLS) must therefore allow only reads on the
catalog tables and no writes to the `meal-images` bucket. The repository has
no SQL or policies; the owner runs these read-only queries in the Supabase
SQL editor (they change nothing). Agents never change Supabase settings.

1. RLS is enabled on every table in `public` (expected: `rls_enabled` is
   true for all rows, at least the five catalog tables):

   ```sql
   select c.relname as table_name, c.relrowsecurity as rls_enabled
   from pg_class c
   join pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relkind = 'r'
   order by 1;
   ```

2. The catalog tables have read policies only (expected: every row has
   `cmd = SELECT`; no `INSERT`, `UPDATE`, `DELETE`, or `ALL`):

   ```sql
   select tablename, policyname, cmd, roles, qual, with_check
   from pg_policies
   where schemaname = 'public'
     and tablename in ('meals', 'ingredients', 'preparation_steps',
                       'tags', 'meal_tags')
   order by tablename, cmd;
   ```

3. Table privileges of the app roles (informational: Supabase grants them
   by default and RLS blocks writes; revoking `INSERT`, `UPDATE`, `DELETE`,
   `TRUNCATE` from `anon` and `authenticated` is optional hardening):

   ```sql
   select table_name, grantee, string_agg(privilege_type, ', ') as privileges
   from information_schema.role_table_grants
   where table_schema = 'public'
     and table_name in ('meals', 'ingredients', 'preparation_steps',
                        'tags', 'meal_tags')
     and grantee in ('anon', 'authenticated')
   group by table_name, grantee
   order by 1, 2;
   ```

4. The image bucket is public for reading and has no write policy for the
   app roles (expected: `meal-images` is `public = true`; no `storage.objects`
   policy with `INSERT`, `UPDATE`, `DELETE`, or `ALL` for `anon`,
   `authenticated`, or `public`):

   ```sql
   select id, public from storage.buckets where id = 'meal-images';

   select policyname, cmd, roles, qual, with_check
   from pg_policies
   where schemaname = 'storage' and tablename = 'objects'
   order by cmd;
   ```

If any check fails, the fix (enable RLS, add a `SELECT`-only policy for
`anon`, remove write policies) is made by the owner in Supabase and recorded
here with the date.

Result: all four checks pass, as reported by the owner on 2026-12-01 (the
query output is not stored here).
