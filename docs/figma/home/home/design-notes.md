# Home — design notes

```text
Figma file key: dEEUDD8LRXORixaknFbKe2
Node ID: 206:7848
Frame: Home (390×1103)
Fetched: 2026-11-29
Status: implemented
```

Implemented 2026-11-29 with the owner's approved answers to section 8:
1. Home header left-aligned.
2. Shared navigation bar updated.
3. `AppColors.surfaceGreen` and `AppColors.trackGreen` added.
4. Refresh button deferred.
5. Bundled font weights kept.
6. Icon avatar kept.

- `reference.png` is the screenshot returned with `get_design_context`
  (363×1024, scaled down from 390×1103).
- `variables.json` is not stored for this frame, because the frame has no bound
  variables (checked 2026-11-29; see `../../app/ui-design-all-screens/`).
- Local renders of the current app are in `build/visual_review/home/home/`
  (ignored by Git, not committed).

Labels: **Confirmed**, **Inferred**, **Proposed**, **Needs clarification**.
Figma sizes are logical pixels at 390 wide, the `AppResponsive` reference, so
no conversion is needed.

## 1. Purpose and ownership

- **Confirmed:** the daily dashboard and root of the bottom navigation (tab 0).
  It shows today's nutrition against the goal, the two logging entry points
  (scan, manual), hydration with quick add, the most recent meal, and one AI
  meal suggestion.
- **Confirmed:** owned by `lib/features/home`. It is fed by `HomeBloc` (dashboard
  data), `WaterBloc` (water card), `MealsBloc` (add to diary, open meal) and
  `RecommendationsBloc` (open recipe).
- **Confirmed:** no domain or data change is needed. `HomeDashboard`,
  `NutritionSummary`, `MacroSummary`, `WaterSummary`, `RecentMeal.imageUrl`,
  `MealSuggestion.imageUrl` and `MealSuggestion.tag` already hold everything
  the frame shows.

## 2. Section hierarchy (Figma)

```text
Home (cream #F7F4EC)
├─ Curved welcome backdrop: green #2A5240, 218 high incl. status bar, bottom radii 64
├─ Welcome (padding 20)
│  ├─ Status bar (system: not drawn by the app)
│  ├─ Brand and profile: "NutriVision" 15 Bold white · avatar 40 circle
│  └─ Greeting (left-aligned, gap 6)
│     ├─ "Good afternoon," 29 Light + " Maya." 29 ExtraBold, white, line 1.13
│     └─ "Wednesday, Oct 14" 12 Regular softGreen
├─ Daily overview (padding 20, gap 12)
│  ├─ Nutrition and logging (gap 8)
│  │  ├─ Today's nutrition card: #EDF0E1, radius 30, padding 14, gap 8,
│  │  │  shadow 0 5 18 rgba(32,62,48,.06)
│  │  │  ├─ Heading: "Today's nutrition" 16 ExtraBold darkGreen ·
│  │  │  │  "From logged food" 12 Regular mutedGreen
│  │  │  ├─ Calories row (gap 16)
│  │  │  │  ├─ Ring 118: "1,240" 32 ExtraBold green, "kcal consumed" 10 muted
│  │  │  │  └─ Balance column (gap 4): "760" 28 ExtraBold + " kcal" 12 Medium (green);
│  │  │  │     "remaining" 12 muted; "Goal " 12 muted + "2,000 kcal" 12 Bold darkGreen
│  │  │  └─ Macro tiles ×3 (gap 8): radius 16, padding 8, gap 5
│  │  │     Protein softGreen · Carbs yellow · Fat peach;
│  │  │     label 12 Regular darkGreen, value 12 Bold darkGreen,
│  │  │     progress track 3 high, green @13% track / green fill
│  │  ├─ Scan a meal: green pill, 52 high, padding L20 R8; scan-line icon 20 lime;
│  │  │  "Scan a meal" 16 ExtraBold lime; trailing 36 lime circle with arrow-up-right
│  │  └─ Log food manually: outline pill 36 high, borderGreen; plus 16 +
│  │     "Log food manually" 12 SemiBold green
│  ├─ Daily activity (gap 12)
│  │  ├─ Water card: softGreen, radius 30, 76 high, padding 16/12
│  │  │  ├─ droplet 16 · "Water" 14 ExtraBold darkGreen · "1,250 / 2,000 ml" 12 Medium green
│  │  │  ├─ 8 segments, 5 high, gap 4: filled green, empty #CAD5BF
│  │  │  └─ Quick add: 54 green circle, "+250 ml" 11 Bold white (one line)
│  │  └─ Recently logged (gap 8)
│  │     ├─ "Recently logged" 16 ExtraBold · "Diary" 12 Bold green + arrow-up-right 14
│  │     └─ Meal card: yellow, radius 30, padding 8, gap 12
│  │        ├─ Photo: peach backing 72, radius 22, photo 68
│  │        ├─ "Lunch · 12:30 PM" 11 muted · name 14 ExtraBold line 1.2 · "Est. 520 kcal" 12 green
│  │        └─ chevron-right 16
│  └─ AI dinner suggestion: green, radius 30, padding 20, gap 12
│     ├─ "AI suggestion" 12 Bold white + chip "For dinner" (lime, 11 Bold green, pad 10/5), gap 8, left-grouped
│     ├─ Title 22 ExtraBold white, line 1.15, right padding 96
│     ├─ Photo 100×100 at top-right (x230, y20)
│     ├─ Description 13 Regular white, line 1.5
│     ├─ Nutrition 2 lines, 12 Regular softGreen
│     └─ Actions: left 36 icon button (refresh glyph) · right lime pill 132×36
│        "Add to diary" 12 ExtraBold green + 20 green circle with check
└─ Floating bottom navigation: white pill 370×60 at x10, padding 6, gap 3,
   shadow 0 4 24 rgba(32,62,48,.15)
   ├─ Active tab: green pill 81×46, icon 18 + "Home" 12 Bold white, horizontal, gap 4
   └─ Inactive tabs: icon 18 above label 12 Medium green, gap 5
```

## 3. Token mapping

| Figma value | NutriVision token | Status |
| --- | --- | --- |
| #F7F4EC | `AppColors.cream` | Confirmed |
| #2A5240 | `AppColors.green` | Confirmed |
| #203E30 | `AppColors.darkGreen` | Confirmed |
| #E1E8D6 | `AppColors.softGreen` | Confirmed |
| #B7D45A | `AppColors.lime` | Confirmed |
| #F1E6B9 | `AppColors.yellow` | Confirmed |
| #F2D7C8 | `AppColors.peach` | Confirmed |
| #657363 | `AppColors.mutedGreen` | Confirmed |
| #B9C8A6 | `AppColors.borderGreen` | Confirmed |
| #EDF0E1 (nutrition card) | none (already hard-coded 11× in features) | **Proposed new token**, needs approval |
| #CAD5BF (empty water segment) | none | **Proposed new token**, or use `borderGreen` |
| rgba(42,82,64,.13) (macro track) | `AppColors.green.withValues(alpha: .13)` | Confirmed (derived) |
| rgba(32,62,48,.06 / .15) shadows | `AppColors.darkGreen.withValues(alpha: …)` | Confirmed (derived) |
| Plus Jakarta Sans 300 Light / 800 ExtraBold | not bundled (only 400–700) | **Needs clarification**: Flutter falls back to the nearest bundled weight |
| Radii 30 / 22 / 16 / 100 | `AppResponsive.value` + `BorderRadius` / `StadiumBorder` | Confirmed |

## 4. Assets and icons

- **Confirmed:** Figma uses Lucide icons (house, calendar-days, compass,
  chart-no-axes-combined, user-round, scan-line, arrow-up-right, plus, droplet,
  chevron-right, check, a refresh glyph).
- **Proposed:** use Material rounded equivalents per the asset guide:
  `home_rounded`, `calendar_month_rounded`, `explore_outlined`,
  `insights_rounded`, `person_outline_rounded`, `center_focus_weak_rounded`,
  `north_east_rounded`, `add_rounded`, `water_drop_outlined`,
  `chevron_right_rounded`, `check_rounded`, `autorenew_rounded`. Nothing to
  download.
- **Confirmed:** the three photos (avatar, chicken bowl, salmon) are sample
  content, not UI assets. Meal and suggestion photos come from
  `RecentMeal.imageUrl` / `MealSuggestion.imageUrl`, with an icon fallback
  when empty.
- **Confirmed:** no user photo exists in the app; Profile also shows an icon.
  *Proposed:* keep the icon avatar on Home rather than show a fixed sample
  photo to every user.

## 5. Current app compared with Figma (render at 390×1103)

| Area | Figma | Current app | Class |
| --- | --- | --- | --- |
| Greeting and date | Left-aligned, 29 / 12 | Centered, 28 / 11; commit `a0a321e` centered all headers on purpose | **Needs clarification** |
| Greeting font | Theme font, Light + ExtraBold | `RichText` without theme font, so the system font is used on device | Confirmed bug |
| Header curve | Radius 64 | Radius 38 | Confirmed difference |
| Nutrition card | #EDF0E1, radius 30, pad 14, shadow | softGreen, radius 24, pad 16, no shadow | Confirmed |
| Calories | Ring 118, "1,240" 32 with separators; vertical balance column with Goal as secondary line | Ring 90, "1240" 22; two equal side-by-side numbers | Confirmed |
| Macro tiles | Protein softGreen, radius 16, 12 px text, 3 px progress bars | Protein cream, radius 8, 10 px text, no progress bars | Confirmed |
| Scan a meal | 52 high, 16 px label, lime 36 circle with ↗ | 50 high, 13 px label, bare → icon | Confirmed |
| Log manually | 36 high, plus icon, 12 SemiBold green | 40 high, "+" character, 11 w600 darkGreen | Confirmed |
| Water card | Radius 30, heading 14/12 inline, segments 5 high, 54 button, one-line "+250 ml" | Radius 21, 9 px `RichText` (system font), icon outside, 44 button with text wrapping to two lines | Confirmed |
| Recently logged | 16 / 12 heading, ↗ icon; card padding 8, radius 30, 72 photo | 14 / 10, open-in-new icon; padding 15, radius 21, 66 icon box, photo ignored | Confirmed |
| AI card | Radius 30; chip next to title; 100 photo; 13 px white description; Add-to-diary pill 132×36 with check circle; refresh button | Radius 24; chip pushed right at 7 px; no photo; 10 px; 9 px button with "✓" glyph; no refresh | Confirmed |
| Bottom navigation | Labels 12 px; active tab is a horizontal icon + label pill | Labels 8.5 px; active tab stacks icon over label; label style lacks theme font | Confirmed; shared `core` widget |
| Text scaling | n/a | `HomeScreen` forces `TextScaler.linear(1.08)`, ignoring the user's text-size setting (the 1.3 render matched 1.0) | Confirmed accessibility bug |
| Numbers | Thousands separators ("1,240", "2,000 ml") | None | Confirmed |

## 6. States and interactions

| Element | Behaviour | Status |
| --- | --- | --- |
| Scan a meal | → `meal-scan` | Confirmed, existing |
| Log food manually | → `food-entry?mode=log` | Confirmed, existing |
| Water card | → `water-tracker`; quick add dispatches `WaterAdded(250)` | Confirmed, existing |
| Diary | → `food-diary` | Confirmed, existing |
| Meal card | `MealSelected` → `meal-details` | Confirmed, existing |
| AI card | Opens `recipe-details`; Add to diary saves the meal and shows the saved sheet | Confirmed, existing |
| Refresh button | No event, use case or repository method exists | **Needs clarification**: not implemented until its behaviour is defined |
| Avatar | → profile | Confirmed, existing |
| Loading | Spinner, unchanged | Inferred, not in Figma |
| Load error | Toast plus message, unchanged | Inferred, not in Figma |
| No meals today | Empty meal card, unchanged; restyled to the new card metrics | Inferred, not in Figma |
| No suggestion | Card hidden, unchanged | Inferred, not in Figma |
| Over goal | "over goal" label, unchanged | Inferred |

**Proposed:** the "Added 250 ml water" success toast repeats a visible state
change (the segments update), which `AGENTS.md` discourages. It's outside the
Figma scope; it is flagged only.

## 7. Responsive behaviour

- Use the Figma values directly through `AppResponsive.value` / `.font` (frame
  width 390 = reference).
- The macro and balance text lose `FittedBox` scaling only where Figma has
  room. Long values keep `maxLines` / ellipsis.
- At 320×568 the floating navigation overlaps the water card while scrolling.
  This is the intended overlay behaviour, and the bottom padding must keep the
  last card scrollable above the bar (Confirmed: currently 118).
- Respect the system text scale, clamped to at most 1.3 with
  `MediaQuery.withClampedTextScaling`, instead of the fixed 1.08.

## 8. Questions for the owner

1. **Header alignment:** Figma is left-aligned; the project centered all
   headers in `a0a321e`. Which wins on Home?
2. **Bottom navigation:** match Figma in the shared `AppFloatingNavigationBar`?
   That changes all 5 tab screens.
3. **New color tokens:** add #EDF0E1 and #CAD5BF to `AppColors`?
4. **Refresh suggestion:** define the behaviour (for example, the next
   recommended recipe for the same meal slot), or leave the button out for
   now?
5. **Light / ExtraBold fonts:** add the two font files (changes the
   `pubspec.yaml` fonts list, no dependency), or accept the nearest bundled
   weights?

## Manual export

`export@2x.png` is a copy of the owner's 2x PNG export from `figma-exports/` (added 2026-11-29). `reference.png` (Figma MCP screenshot) stays the comparison reference; use the export for finer detail.
