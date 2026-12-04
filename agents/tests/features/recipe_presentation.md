# Recipe Presentation Test Plan

## Scope

Post-integration fixes after the Supabase meal catalog went live:

1. **Recipe image loading:** `lib/core/widgets/app_network_image.dart`
   (`AppNetworkImage`, `NetworkImageBytesCache`, `CachedNetworkImageProvider`)
   replaces `Image.network` in Discover/Recipe Search/Saved cards, the Recipe
   Details hero, the Add-to-plan sheet, and Home's food images. Built-in
   Flutter only; no new dependency.
2. **Ingredients and steps:** `RecipeIngredientsSection` and
   `RecipeCookingStepsSection` in `recipe_details_widgets.dart`;
   `MealRecipeMapper.toIngredient` hides quantities already in the name.
3. **Home AI suggestion card:** `_AiSuggestionCard` in `home_widgets.dart`
   reserves a two-line title area at the current text scale.

Supabase URLs (`meals.image_url`), DTOs, repository architecture, routes, and
state management are unchanged.

## Verification Cases

1. Each image URL is downloaded once per session; concurrent and later loads,
   and different decode sizes, share it. Failures are not cached.
2. Photos decode near their display size in 256 px steps (max 1536 px).
3. A placeholder shows immediately; a broken or missing URL shows the icon
   fallback.
4. In a 50-card `Column` (as in Recipe Search) only photos within about half
   a screen of the viewport start loading.
5. Ingredients use the original "name | amount" rows (owner decision,
   2026-11-30). A trailing amount in the stored name is shown on the right
   (`fava beans 250 g` → `fava beans` | `250 g`); text is split, never
   changed. `as listed` is never shown; names without a trailing amount stay
   whole. Long names wrap without overflow at 320 px @ 1.3.
6. Steps keep the original style (top-aligned number, muted instruction),
   are numbered 1…n in `step_number` order, and get no invented titles. The
   empty prep/cook timing line is hidden.
7. The AI suggestion card reserves two title lines, so one- and two-line
   titles share one layout (390 @ 1.0 and 320 @ 1.3). Titles are never
   truncated with "…"; longer ones add lines.

Executable tests: `test/features/recipe_presentation_test.dart`.

## Manual check (live catalog)

Open Discover, Recipe Search (scroll the full list), a recipe, back, and the
same recipe again: photos should appear without re-downloading. Compare the
Home suggestion card across Swap for short and long recipe names.
