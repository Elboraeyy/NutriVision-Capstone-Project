# Water Tracker — design notes

```text
Figma file key: dEEUDD8LRXORixaknFbKe2
Node ID: 206:8344
Frame: Water Tracker (390×900)
Fetched: 2026-11-29
Status: implemented
```

Implemented in `water_tracker/presentation/` (`WaterTrackerHeader`, screen on
`AppOverlayScaffold` with the summary card as a floating foreground, restyled
widgets). Local renders: `build/visual_review/water_tracker/water-tracker/`
(ignored by Git).

`reference.png` is the screenshot returned with `get_design_context`; it matches
the copy cached earlier. `get_variable_defs` was not called: every color in the
frame already maps to `AppColors` (see
`docs/figma/app/ui-design-all-screens/variables.json`).

Known frame issue: `Hydration content` is declared `min-h 864` from y=154, past
the 900 frame and over `Navigation area` (y=807). The visible content ends near
y=682, so this is a frame-sizing mistake, not a layout to reproduce.

## Structure (Figma, 390 reference)

- **Screen header** (154 high including the 40 status bar; padding 20, gap 4,
  left-aligned).
  - **Backdrop:** green, 218 high from the top, bottom radius 64. It runs 64
    below the header, behind the summary card.
  - Back row 40 high: arrow-left 20, gap 10, "Home" 13 ExtraBold white; avatar
    40 circle on the right.
  - Title "Every sip counts." 27 ExtraBold white, line 1.2.
  - Subtitle "Water tracker · Wednesday, Oct 14" 12 Regular softGreen, line 1.45.
- **Hydration content** (starts at y=154; padding 20; gap 16; bottom 12).
  - **Water summary card:** softGreen, radius 30, padding 16, gap 12.
    - Heading: droplet 19, gap 7, "Today’s water" 16 ExtraBold darkGreen.
      Status chip: lime, pill, padding 10/5, "62.5% of goal" 11 Bold darkGreen.
    - Amount: "1,250" 44 ExtraBold **green** (not darkGreen), line 1.1, plus
      " ml" 16 Medium green.
    - Caption: "Consumed water · Shared with Home and Progress" 12 Regular
      mutedGreen.
    - Segmented goal: 8 segments, 8 high, gap 4, pill radius; filled green,
      empty trackGreen.
    - Goal labels, 11: "0 ml" Regular mutedGreen, then "Daily goal 2,000 ml"
      Bold darkGreen.
    - "750 ml remaining" 13 Bold darkGreen.
  - **Quick add** (gap 10).
    - Title "Quick add" 16 ExtraBold darkGreen.
    - Three tiles: gap 8, each 64 high, radius 16, plus icon 16, gap 3, label
      13 Bold.
      - Idle: surfaceGreen, green icon and label.
      - Selected: green, lime icon, white label.
  - **Custom water amount card:** surfaceGreen, radius 30, padding 16, gap 10.
    - Title "Add your own amount" 16 ExtraBold darkGreen, **inside** the card.
    - Amount input: 46 high, cream fill, 1 px borderGreen, radius 16, padding
      14; hint "Enter amount" 13 Regular mutedGreen; suffix "ml" 13 Bold
      darkGreen.
    - Action: green pill, 52 high, padding left 20 / right 8; "Add water" 14
      ExtraBold lime; 36 lime circle with a plus icon.
- **Navigation area:** the existing `AppFloatingNavigationBar` with Home active.
  The status bar and home indicator come from the system.

## Token mapping

| Figma | NutriVision |
| --- | --- |
| #2A5240 | `AppColors.green` |
| #203E30 | `AppColors.darkGreen` |
| #F7F4EC | `AppColors.cream` |
| #E1E8D6 | `AppColors.softGreen` |
| #EDF0E1 | `AppColors.surfaceGreen` |
| #B7D45A | `AppColors.lime` |
| #657363 | `AppColors.mutedGreen` |
| #B9C8A6 | `AppColors.borderGreen` |
| #CAD5BF | `AppColors.trackGreen` |
| Sizes at 390 | `AppResponsive.value` / `AppResponsive.font` (390 reference, no conversion) |
| Lucide arrow-left, droplet, plus | Material `arrow_back`, `water_drop_outlined`, `add` (no asset download) |
| Avatar photo | Icon avatar, matching the Home decision (`docs/figma/home/home`) |

## Differences from the current implementation

| Area | Current code | Figma |
| --- | --- | --- |
| Header layout | Title and subtitle centered, title 24 | Left-aligned, title 27, subtitle Regular |
| Header shape | 165 high, radius 38, avatar 38 | 218 backdrop, radius 64, avatar 40 |
| Overlap | `Transform.translate` by 24 in a plain `Scaffold` | Card starts 64 above the backdrop edge; the project rule calls for `AppOverlayScaffold` |
| Summary card | Padding 18, radius 28, amount 40 darkGreen, caption 11 Medium | Padding 16, radius 30, gap 12, amount 44 green, caption 12 Regular |
| Segments | Empty: borderGreen at 45% alpha, radius 4 | Empty: trackGreen, pill radius |
| Chip | Padding 10/4, w800 | Padding 10/5, Bold |
| Quick add | Tile 68 high, gap 10, idle softGreen, selected darkGreen, "+" as text | Tile 64 high, gap 8, idle surfaceGreen, selected green, 16 plus icon |
| Custom card | Title outside; softGreen, radius 24; input 54 high with hard-coded `0xFFF4F6EE` fill; darkGreen button, 34 circle | Title inside; surfaceGreen, radius 30; input 46 high, cream fill; green button, 36 circle |
| Feedback | Success toast on every add; an invalid custom amount is ignored silently | No toast in the design |

## Decisions

| Item | Decision | Class |
| --- | --- | --- |
| Scope | Presentation only: the screen and the three widgets. The domain, data, Bloc, route and Home sync stay unchanged | Confirmed |
| Header | Water-specific left-aligned header in `water_tracker/presentation/widgets/`. Shared `AppGreenHeader` (centered) and the meals `MealFlowHeader` stay untouched | Proposed |
| Layout | Move to `AppOverlayScaffold`, with the summary card scrolling under a transparent overlap area | Proposed |
| Date | Keep the live date (`intl` `EEEE, MMM d`); Figma's "Wednesday, Oct 14" is sample data | Confirmed |
| Amounts and percentages | Keep values from `WaterBloc`; Figma numbers are sample data | Confirmed |
| Apostrophe | Keep "Today's water" with a straight apostrophe so existing tests and finders remain valid | Proposed |
| Quick-add toast | Remove the success toast: the amount, segments and chip already update in view, so the toast is redundant under the toast policy | Proposed |
| Custom amount | Keep a success toast for a typed amount; add a `warning` toast for an empty or zero entry, which is currently ignored silently | Proposed |
| Avatar | Icon avatar, as on Home | Inferred |
| Text scaling | Header text capped at 1.15 within the fixed header; card content grows without overflow | Proposed |

Owner approved all proposed decisions on 2026-11-29.

## Manual export

`export@2x.png` is a copy of the owner's 2x PNG export from `figma-exports/` (added 2026-11-29). `reference.png` (Figma MCP screenshot) stays the comparison reference; use the export for finer detail.
