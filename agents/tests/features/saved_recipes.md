# Saved Recipes Test Plan

## Scope

Presentation alignment of `SavedRecipesScreen` (route `saved-recipes`,
`/discover/saved`) with Figma frame `206:6540` "Saved Recipes" (see
`docs/figma/recommendations/saved-recipes/design-notes.md`).
`RecommendationsBloc`, routes and dependencies are unchanged.

Changes:

- `saved_recipes_screen.dart` rewritten: "‹ Discover" header with "Saved
  recipes" as the current page, search, "N saved recipes" with a sort menu
  (`SavedRecipesSort`: Recently saved, Name A–Z, Lowest calories), the newest
  recipe as a `FeaturedRecipeCard`, the rest as `EverydayRecipeCard`s.
  The old "Why saved recipes are kept" box (not in Figma) was removed.
- `DiscoverHeader` (shared): new optional `backLabel` (default "Back") and
  `savedSelected` (filled icon, not a link, "current page" label).
- `RecipeBookmarkButton` (shared): the saved state is now a lime circle with
  an outlined checked bookmark, as in Figma. This also shows on Discover and
  Recipe Search for saved recipes; unsaved buttons are unchanged.
- `InMemoryRecommendationsRepository.getSavedRecipes` returns the most
  recently saved first (the contract documents it), so "Recently saved" is
  real. No contract signature changed.

Decisions (2026-11-29): no toast when a recipe is un-saved (the card leaves
the list; `AppToast` has no undo action); sort is local screen state.

## Verification Cases

1. Repository: saved recipes come back newest first, marked saved.
2. Header "‹ Discover" (labelled "Back to Discover"), "Saved recipes" as a
   non-button current page, title, subtitle; search pill; "3 saved recipes"
   and "Recently saved"; newest recipe featured with its tagline; bookmark
   buttons expose the toggled state.
3. Search narrows the list ("1 saved recipe"); no match shows "No saved
   recipes match “…”" with "Clear search".
4. The sort menu reorders by name and by calories.
5. Removing a bookmark drops the card and updates the count, no toast.
6. A card opens recipe details with its id.
7. "Discover" returns to the previous screen.
8. No saved recipes shows "No saved recipes yet" with "Explore recipes",
   which returns to Discover; no search pill.
9. A failed load shows "Couldn’t load saved recipes" with "Try again",
   which recovers.
10. No overflow at 320×568, 390×844, 430×932 and text scale 1.0 / 1.3, and
    the empty state at 320×568 / 1.3.

## Executable Proof

- [`test/features/saved_recipes_screen_test.dart`](../../../test/features/saved_recipes_screen_test.dart)
  covers cases 1–10.
- [`test/features/meals_and_recipes_test.dart`](../../../test/features/meals_and_recipes_test.dart)
  covers the empty state.
- Visual comparison: local renders in
  `build/visual_review/recommendations/saved-recipes/after/`.
