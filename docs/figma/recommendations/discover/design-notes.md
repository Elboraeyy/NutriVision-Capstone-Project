# Discover (pushed variant) — design notes

```text
Figma file key: dEEUDD8LRXORixaknFbKe2
Node ID: 206:8691
Frame: Discover (390×1012)
Fetched: 2026-11-29
Status: analyzed (deferred)
Source: manual 2x PNG export "figma-exports/Discover.png" (780×2024); no Figma MCP data
```

Labels: **Observed** = visible in `reference.png` or sampled from its pixels.
**Estimated** = measured by eye from the 2x export and converted to the 390
reference; check it during the visual comparison. There is no Figma layer data
for this frame, so exact font sizes, radii, shadows and spacing are estimates.

Code target: `recommendations/presentation/screens/discover_screen.dart` (back-button variant)

## Layout (Observed; sizes Estimated)
Same content as Discover Home, but the header starts with "‹ Back" instead of "NutriVision", there is no "Chat with AI" button and no bottom navigation (home indicator only). Content x starts at 20 (frame not offset).

## Token mapping (Observed by pixel sampling)

| Figma colour | Use | NutriVision token |
| --- | --- | --- |
| #EDF0E1 | cards | `AppColors.surfaceGreen` |

All other colours on this frame match the palette summary in
[`../../app/ui-design-all-screens/design-notes.md`](../../app/ui-design-all-screens/design-notes.md#7-manual-export-palette).

## Typography (Estimated, PlusJakartaSans via the theme)

| Role | Size / weight (390 ref) | Wrap in |
| --- | --- | --- |
| Back / context label | 14 Bold, cream | `AppResponsive.font(context, 14)` |
| Header title | 30 ExtraBold, cream | `AppResponsive.font(context, 30)` |
| Header subtitle | 14 Regular, cream ~80% | `AppResponsive.font(context, 14)` |

## Assets

Same as Discover Home.

## States, interactions and feedback

Same as Discover Home.

## Accessibility

Back control labelled.

## Open questions

Which flow opens this variant (e.g. Edit Meal Plan → "Replace meal from Discover")? It is a near-duplicate of Discover Home; implement as one screen with a parameter.

**Decided (owner, 2026-11-29):** not built yet. No route or flow opens it
("Replace meal from Discover" opens Recipe Search). `DiscoverHeader` already
supports `showBack`, so the variant is a small addition once a flow needs it.

**Re-verified (2026-11-29, UI completion pass):** still deferred. Every
navigation to Discover in `lib/` (Home, Meal Plan, Weekly Meal Plan, Profile,
Progress, Insights, Water Tracker, Recipe Details/Search, Saved Recipes and
the progress repository's `targetRouteName`) uses `context.go('/discover')` /
the `discover` tab route, which shows Discover Home (#21) with the bottom
navigation. No flow pushes Discover as a stacked page that would need this
Back-button variant, and Figma's only candidate ("Replace meal from
Discover") opens Recipe Search in replace mode. A flow was not invented to
mark this frame implemented. If a stacked entry is added later, reuse
`DiscoverScreen` with `DiscoverHeader(showBack: true)` and hide the
"Chat with AI" button and bottom navigation.
