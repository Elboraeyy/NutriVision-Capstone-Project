# Recipe Details Test Plan

## Scope

Presentation alignment of `RecipeDetailsScreen` (route `recipe-details`,
`/recommendations/recipe?id=`) with Figma frame `206:6617` "Recipe Details"
(see `docs/figma/recommendations/recipe-details/design-notes.md`).
`RecommendationsBloc`, domain, data, routes and dependencies are unchanged.
The "Add to Meal Plan" sheet (#26 Popup Confirmation 2) keeps its current
look and logic until its own screen task.

Changes:

- Header: the shared `DiscoverHeader` ("‹ Back", "Recipe details", "A fresh
  favorite, step by step.") replaces `RecipeDetailsHeader` (its "DISCOVER"
  badge and header bookmark are gone).
- `recipe_details_widgets.dart`: `RecipeHeroCard` (230 high photo, bookmark
  in the corner, no kcal badge), `RecipeTitleSection` (title, outlined /
  yellow / green chips, description), `RecipeIngredientsSection` (rows with
  dividers; allergen notice kept), `RecipeCookingStepsSection` (number
  circles, no cards), `RecipeNutritionBreakdownCard` (four tiles: kcal,
  protein, carbs, fat), `RecipeActionSection` (outline "Add to Meal Plan",
  helper). `RecipeInfoChip` was removed (unused elsewhere).
- Prep/cook label: the data already says "Prep 10" / "Cook 15 min" / "No
  cook", which used to render as "Prep Prep 10 · Cook Cook 15 min"; the words
  are now only added when missing.
- An unknown recipe id shows "Couldn’t find this recipe" with "Back to
  Discover" instead of the fallback sample recipe; loading shows a spinner.
  The fallback is still used only when no `RecommendationsBloc` exists
  (isolated tests).

Decisions (2026-11-29):

- Section order follows Figma: ingredients, steps, then nutrition.
- The bookmark (not in Figma) stays as the shared `RecipeBookmarkButton` on
  the photo; no toast when it toggles (as on Discover / Saved Recipes).
- "Log to today’s diary" (not in Figma) stays as a text button under the
  helper, with its success toast.
- The nutrition note is Figma's disclaimer; the old "% of daily target" line
  was dropped.

## Verification Cases

1. Header, photo, title, the three chips, description, all ingredient rows
   (name + amount), "Let’s get cooking" with "Prep 10 · Cook 15 min", four
   steps labelled "Step N of 4", nutrition card with four tiles and the
   disclaimer, "Add to Meal Plan", the helper and "Log to today’s diary".
2. The bookmark toggles the saved state (exposed as toggled), no toast.
3. "Add to Meal Plan" opens the planning sheet.
4. "Log to today’s diary" saves the recipe and shows the success toast.
5. An unknown id shows the not-found message; "Back to Discover" returns.
6. "Back" returns to the previous screen.
7. No overflow at 320×568, 390×844, 430×932 and text scale 1.0 / 1.3 while
   scrolling to the end.
8. Accessibility: title and section headers; steps as "Step N of M";
   ingredient rows and nutrition tiles read as single labels.

## Executable Proof

- [`test/features/recipe_details_screen_test.dart`](../../../test/features/recipe_details_screen_test.dart)
  covers cases 1–7.
- [`test/features/meals_and_recipes_test.dart`](../../../test/features/meals_and_recipes_test.dart)
  covers the standalone (no bloc) render, and
  [`test/features/full_figma_flow_test.dart`](../../../test/features/full_figma_flow_test.dart)
  the AI Conversation → Recipe Details journey.
- Visual comparison: local renders in
  `build/visual_review/recommendations/recipe-details/after/`.

## Update 2026-11-29 · owner UI review fixes

- "Log to today’s diary" was removed from Recipe Details (owner decision).
  "Add to Meal Plan" stays. Logging elsewhere (Meal Plan check, Add
  Manually, scan) is unchanged.

Tests: `test/features/recipe_details_screen_test.dart` asserts the action
is gone.

## Catalog unit words (owner request, 2026-12-03)

The recipe catalog writes units as "1 small spoon (5 ml)", "2 large spoon
(30 g)", "1/2 cup", "1 clove", "1 piece", "1 slice", "1/2 medium", "100 g",
"180 ml" (read by the owner from `ingredients.quantity`; no "tsp" or "tbsp").
The app now uses the same words:

- `catalogUnits` (`lib/core/utils/kitchen_units.dart`) turns tsp/teaspoon into
  "small spoon" and tbsp/tablespoon into "large spoon" in AI-written recipes
  (ingredients and steps); the built-in sample recipes were rewritten.
- Food unit pickers and labels (Add food, Make it your meal, Meal details)
  show "small spoon" / "large spoon" through `unitLabel`; the stored unit stays
  "tsp" / "tbsp" because the gram conversions use it.
- The `ai-chat` prompt asks for the catalog's words and never tbsp, tsp,
  tablespoon, teaspoon, oz, or lb. Needs the owner to redeploy `ai-chat`.

Executable tests: `test/core/kitchen_units_test.dart` (conversion, labels, no
abbreviations in the sample recipes, an AI recipe shows the catalog words) and
`backend/supabase/functions/ai-chat/logic_test.ts` (the prompt names the
words); all failed first.
