# Recipe Search & Filters Test Plan

## Scope

Presentation alignment of `RecipeSearchScreen` (route `recipe-search`,
`/discover/search`) with Figma frame `206:6745` "Recipe Search & Filters"
(see `docs/figma/recommendations/recipe-search-filters/design-notes.md`).
`RecommendationsBloc`, domain, data, routes and dependencies are unchanged.

Changes:

- New `recommendations/presentation/widgets/recipe_search_widgets.dart`:
  `RecipeRefinePanel`, `RecipeFilterSlider` (lime thumb with a dark green
  ring; the protein track highlights from the thumb up for "at least"),
  `RecipeReplaceNotice`, `RecipeUseForPlanButton`.
- The old `RefineRecipesPanel` (hard-coded colours, only used here) was
  removed from `discover_widgets.dart`.
- Reused: `DiscoverHeader` (new `RecipeSearchScreen.headerHeight` = 120),
  `DiscoverSearchBar`, `EverydayRecipeCard`, `DiscoverStatusMessage`,
  `AppActionButton` (search icon), `AppFloatingNavigationBar`.

Decisions (2026-11-29):

- Browse mode shows "NutriVision" like Figma (no back link); replace mode
  (from a meal plan) keeps "‹ Back", the notice and "Use for plan".
- Selected ingredients are green ✓ chips; while none are selected, three
  pantry suggestions (profile favourites, then defaults) show as outlined
  "+" chips. Typed ingredients are added on submit; duplicates in another
  case are ignored; tapping a selected chip removes it.
- Filters apply as they change; "Show N recipes" scrolls to the results.
- The search bar filter icon hides/shows the refine card.
- Toasts removed for Reset, "Show N recipes" and bookmark toggles (the UI
  already shows the change). The replace-mode success toast stays.
- "1 recipe matches" / "N recipes match" kept (grammatically correct).

## Verification Cases

1. Header, search pill with filter icon, refine card (Reset, ingredient
   field, three suggestions, helper, both sliders with value and range
   labels, "Show N recipes"), results heading and cards; no "Back".
2. Searching "Salmon" narrows to "Lemon salmon & couscous", "1 recipe
   matches", "Show 1 recipe".
3. Suggestions and typed ingredients become selected chips (selected state
   exposed); suggestions hide; duplicates ignored; a tap removes a chip.
4. Sliders change the calorie and protein filters, labels and results, and
   announce their value.
5. Reset clears search, ingredients and sliders without a toast.
6. "Show N recipes" scrolls to the results without a toast.
7. The filter icon hides and shows the refine card.
8. No matches shows "No recipes match these filters" with "Reset filters".
9. A failed load shows "Couldn’t load recipes" with "Try again", which
   recovers.
10. Cards open details with the recipe id; bookmarks toggle with no toast;
    "Saved recipes" opens the saved list.
11. Replace mode shows "Choose a replacement.", "Back" and "Use for plan",
    replaces the planned meal, confirms and returns.
12. No overflow at 320×568, 390×844, 430×932 and text scale 1.0 / 1.3, and
    in replace mode at 320×568 / 1.3.

## Executable Proof

- [`test/features/recipe_search_screen_test.dart`](../../../test/features/recipe_search_screen_test.dart)
  covers cases 1–12.
- [`test/features/meals_and_recipes_test.dart`](../../../test/features/meals_and_recipes_test.dart)
  covers basic rendering.
- Visual comparison: local renders in
  `build/visual_review/recommendations/recipe-search-filters/after/`.
