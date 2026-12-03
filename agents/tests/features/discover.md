# Discover Tab Test Plan

## Scope

Presentation alignment of `DiscoverScreen` (route `discover`) with Figma frame
`206:6851` "Discover Home" (see
`docs/figma/recommendations/discover-home/design-notes.md`).
`RecommendationsBloc`, domain, data, routes and dependencies are unchanged.

Shared widget changes in `discover_widgets.dart`: `DiscoverHeader` is now
left-aligned (new `height` parameter; Discover passes
`DiscoverHeader.discoverHeight`, Recipe Search and Saved Recipes keep the
standard height), `DiscoverSearchBar`, `PreferenceNotice`,
`FeaturedRecipeCard`, `EverydayRecipeCard` and `ChatWithAiBanner` follow the
Figma frame; new `RecipeBookmarkButton`,
`DiscoverSeeAllLink` and `DiscoverStatusMessage`.

Owner decisions (2026-11-29): keep the category chips (restyled); show the
featured recipe plus two matching recipes, then "See all recipes" (opens
Recipe Search) instead of the "Everyday recipes" list; build only the tab
variant (the pushed "Discover" frame 206:8691 waits until a flow opens it);
no toast on bookmark toggles. Owner decision (2026-12-03): the category
chips under the search were removed; the preference notice stays.

## Verification Cases

1. The tab shows "NutriVision", "Saved recipes", the title and subtitle, the
   search pill, the preference notice (no category chips), "You might like these
   Meals", the featured card, two recipe cards, "See all recipes" and "Chat
   with AI"; no "Everyday recipes" list.
2. Time and difficulty are not repeated ("30 min · Easy").
3. "Saved recipes", the search pill, the filter icon, "See all recipes",
   "Chat with AI" and a recipe card open their routes (details with the
   recipe id).
4. A bookmark toggles the saved state, its label changes ("Save X" /
   "Remove X from saved recipes"), and no toast is shown.
5. No category chips are shown under the search (removed 2026-12-03).
6. A failed load shows "Couldn’t load recommendations" with "Try again",
   which recovers; no recommendations shows the empty message.
7. No overflow at 320×568, 390×844, 430×932 and text scale 1.0 / 1.3, also
   with the wider test font (header row and "See all recipes" shrink with an
   ellipsis).
8. Accessibility: header semantics on the title and section; one label per
   recipe card; bookmark buttons expose recipe name and toggled state; chips
   expose selected state; the filter icon has a tooltip.

## Executable Proof

- [`test/features/discover_screen_test.dart`](../../../test/features/discover_screen_test.dart)
  covers cases 1–7.
- [`test/features/meals_and_recipes_test.dart`](../../../test/features/meals_and_recipes_test.dart)
  and [`test/features/full_figma_flow_test.dart`](../../../test/features/full_figma_flow_test.dart)
  cover rendering and the Discover → Chat with AI journey.
- Case 8 is checked in review and the visual comparison.

## Update 2026-11-29 · owner UI review fixes

- "Chat with AI" is a floating pill above the bottom navigation (right
  aligned, shadow, safe-area aware through the navigation offset); it stays
  in place while the list scrolls and the list ends clear of it.

Tests: `test/features/discover_screen_test.dart` (position, stays visible
while scrolling, opens `ai-chat` at 320, 390 and 430 widths).

## Update 2026-11-29 · Chat with AI collapses on scroll (owner manual test)

- Issue: the floating "Chat with AI" pill always showed its full label and
  covered a large part of the recipe cards.
- Change: `ChatWithAiBanner(expanded:)` (floating only). `DiscoverScreen`
  listens to the vertical body scroll (depth 0): within 24 of the top or
  while scrolling up it is expanded; while scrolling down it collapses to the
  52 green circle with the lime ✦. Width and label opacity animate together
  over 220 ms; the right/bottom anchor above the navigation is unchanged.
  The semantics label stays "Chat with AI" and it opens `ai-chat` in both
  states. Local UI state only (`setState` on change), no Bloc.
- Tests (`test/features/discover_screen_test.dart`, 320×568, 390×844,
  430×932): expanded at the top; collapsed to a circle after scrolling down
  with the same anchor; still opens the chat when collapsed; expands again
  after scrolling up.
