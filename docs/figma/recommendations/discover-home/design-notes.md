# Discover Home — design notes

```text
Figma file key: dEEUDD8LRXORixaknFbKe2
Node ID: 206:6851
Frame: Discover Home (390×1154)
Fetched: 2026-11-29
Status: implemented
Source: manual 2x PNG export "figma-exports/Discover Home.png" (836×2314); no Figma MCP data
```

Labels: **Observed** = visible in `reference.png` or sampled from its pixels.
**Estimated** = measured by eye from the 2x export and converted to the 390
reference; check it during the visual comparison. There is no Figma layer data
for this frame, so exact font sizes, radii, shadows and spacing are estimates.

Code target: `recommendations/presentation/screens/discover_screen.dart` (tab root, route `discover`)

## Layout (Observed; sizes Estimated)
Export offset: 418 wide at 1x because the bottom navigation shadow bleeds; the frame starts at x = 14 (Observed opaque columns 28…807 at 2x). Subtract 14 when measuring.

1. Header (≈ 171): "NutriVision" + "🔖 Saved recipes" (right), **"A little inspiration."**, "Good food, made for your everyday."
2. White search pill "Search recipes or ingredients" with 🔍 and filter icon.
3. "🛡 Uses your saved food preferences & allergy settings." 12.
4. "You might like these Meals" 18 ExtraBold.
5. Featured card (`surfaceGreen`, radius ≈ 24): photo ≈ 330×176, "Lemon salmon & couscous" 22 ExtraBold, bookmark circle, "25 min · Easy", "Est. 420 kcal · 30 g protein", "Per serving · Fresh, bright & satisfying".
6. Two horizontal recipe cards (photo ≈ 96×130 left, title 16 ExtraBold, meta, kcal/protein, bookmark).
7. Primary pill "Chat with AI" (lime ✦ circle).
8. Floating bottom navigation, "Discover" selected.

## Token mapping (Observed by pixel sampling)

| Figma colour | Use | NutriVision token |
| --- | --- | --- |
| #EDF0E1 | recipe cards | `AppColors.surfaceGreen` |
| #FFFFFF | search, bookmark circles | `Colors.white` |

All other colours on this frame match the palette summary in
[`../../app/ui-design-all-screens/design-notes.md`](../../app/ui-design-all-screens/design-notes.md#7-manual-export-palette).

## Typography (Estimated, PlusJakartaSans via the theme)

| Role | Size / weight (390 ref) | Wrap in |
| --- | --- | --- |
| Back / context label | 14 Bold, cream | `AppResponsive.font(context, 14)` |
| Header title | 30 ExtraBold, cream | `AppResponsive.font(context, 30)` |
| Header subtitle | 14 Regular, cream ~80% | `AppResponsive.font(context, 14)` |
| Featured title | 22 ExtraBold | `font(22)` |

## Assets

Recipe photos (existing).

## States, interactions and feedback

Bookmark toggle visible in UI (no toast). Empty/failed recommendations needed.

## Accessibility

Bookmark buttons labelled with recipe name and state.

## Open questions

See Discover (pushed variant) — deferred until a flow opens it.

## Implementation (2026-11-29)

- Header: `DiscoverHeader` left-aligned, body height 125 (the 171 Figma
  header) via the new `height` parameter: "NutriVision" 15 Bold and a plain
  "🔖 Saved recipes" link (saved count in its semantics label), title 30
  ExtraBold, subtitle 14 `softGreen`. Both top-row items shrink with an
  ellipsis instead of overflowing. Recipe Search and Saved Recipes keep the
  standard height until their frames are implemented.
- Body: white search pill (`borderGreen`, 24 icons, filter `IconButton`);
  preference notice 13 (the category chips were removed by the owner on
  2026-12-03); "You might
  like these Meals" 20 ExtraBold; `FeaturedRecipeCard` (`surfaceGreen`,
  radius 28, 175 photo, title 21 ExtraBold, white bookmark circle, meta 13,
  nutrition 15 Bold, tagline 13); two `EverydayRecipeCard`s (96×130 photo,
  title 16 ExtraBold beside the bookmark, meta 13, nutrition 14 Bold);
  "See all recipes" outline pill (owner decision, replaces the "Everyday
  recipes" list); `ChatWithAiBanner` (lime label, lime ✦ circle); floating
  navigation.
- Bookmarks: `RecipeBookmarkButton` (44 tap target, toggled semantics); no
  toast (the icon shows the state).
- Time · difficulty is not repeated when the time label already contains it
  ("30 min · Easy").
- Loading spinner, "Couldn’t load recommendations" with "Try again", and an
  empty-recommendations message.
- Hard-coded colours removed (`0xFFDCE1D2`, `0xFF203E30`, `0xFFEDF0E1`,
  `0xFFBDE274`).

**Intentional differences:** "See all recipes" (owner decision); photos use the icon fallback until `image_url` exists; the
featured title is 21 (Figma 22) because Flutter renders the font wider than
the export, which kept "Lemon salmon & couscous" on one line.

Renders: `build/visual_review/recommendations/discover-home/after/` (320×568,
390×844, 430×932 at text scale 1.0 and 1.3, top and end, plus 390×1154 full
length). Baseline: `.../before/`. No overflow. Header and search are within
≈ 1–2 px of the reference; later sections shift by the chip row.

## Update 2026-11-29 · owner UI review fixes

Intentional difference: "Chat with AI" (item 7) is a floating pill above the
navigation instead of the last list item, so it is visible on open.
