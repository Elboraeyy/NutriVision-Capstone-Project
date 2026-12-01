# View In Diary — design notes

```text
Figma file key: dEEUDD8LRXORixaknFbKe2
Node ID: 206:7319
Frame: View In diary (390×1645)
Fetched: 2026-11-29
Status: implemented
Source: manual 2x PNG export "figma-exports/View In diary.png" (780×3290); no Figma MCP data
```

Labels: **Observed** = visible in `reference.png` or sampled from its pixels.
**Estimated** = measured by eye from the 2x export and converted to the 390
reference; check it during the visual comparison. There is no Figma layer data
for this frame, so exact font sizes, radii, shadows and spacing are estimates.

Code target: `lib/features/meals/presentation/screens/food_diary_screen.dart` (route `food-diary`)

## Layout (Observed; sizes Estimated)

1. **Flow header** (dark green `green`, bottom radius ≈ 36, height ≈ 184 incl. status bar)
   - `← Home` back label; title **"Your food diary"**; subtitle "A little more clarity, meal by meal."
   - Observed: same header family as Meal Details / Add Manually → reuse `MealFlowHeader`
     (`lib/features/meals/presentation/widgets/meal_flow_header.dart`).
2. **Date switcher** (y ≈ 200): two 44 circular outline buttons (`borderGreen` 1 px, cream fill)
   with `‹` / `›`; centre "Wednesday, Oct 14" 16 Bold darkGreen over "Today" 12 mutedGreen.
3. **Daily intake card** (`surfaceGreen`, radius ≈ 30, padding 16):
   - Row: "Daily intake" 18 Bold · trailing "Logged food only" 12 mutedGreen.
   - Ring (≈ 116 diameter, `trackGreen` stroke ≈ 4, no visible progress arc) with
     "1,760" 32 ExtraBold + "kcal consumed" 11 mutedGreen.
   - Right column: "240 kcal" 28 ExtraBold, "remaining" 13 mutedGreen, "Goal 2,000 kcal" 13 darkGreen.
   - Three macro tiles (Protein `softGreen`, Carbs `yellow`, Fat `peach`; radius ≈ 16):
     label 13, value "85 / 120 g" 13 ExtraBold, thin progress bar (darkGreen fill on lighter track).
     Observed: identical to the Home nutrition tiles → reuse the Home macro tile widget if it is
     public, otherwise a meals-local widget (no cross-feature import of private widgets).
4. **Meal sections** — repeated for Breakfast, Lunch, Dinner, Snacks:
   - Row: section title 20 ExtraBold darkGreen · trailing "Your breakfast" 13 mutedGreen.
   - **Logged-meal card** (radius ≈ 28, padding 16): 52 circle (cream) with an outline icon or a
     meal photo; "Eaten · 8:15 AM" 12 mutedGreen; meal name 16 ExtraBold; `›` chevron;
     "Est. 480 kcal" 15 ExtraBold; "25 g protein · 59 g carbs · 16 g fat" 13 Regular.
   - Card colour varies by section: Breakfast `softGreen`, Lunch `yellow`, Snacks `peach`.
     Inferred: colour rotates per meal slot (same rotation as Meal Plan cards); colour is
     decorative only — the section title carries the meaning.
   - Breakfast and Snacks use an outline icon (bowl, cherries); Lunch uses a food photo.
5. **Empty-slot state (Dinner)**: "No dinner logged yet" 15 Bold + "Add what you ate, or confirm a
   planned meal below." 13 mutedGreen, followed by an **AI suggestion card** identical to the Home
   AI suggestion card (dark `green`, "AI suggestion" + lime "For dinner" chip, round photo,
   "Lemon salmon & couscous", reason text, estimate lines, lime refresh button,
   lime "Add to diary ✓" pill).
6. Footnote: "Daily totals are estimates from your 3 eaten entries. Planned and saved recipes are
   excluded." 12 mutedGreen.
7. **No bottom navigation** (home indicator only) — this is a pushed screen.

## Token mapping (Observed by pixel sampling)

| Figma colour | Use | NutriVision token |
| --- | --- | --- |
| #2A5240 | header, AI card | `AppColors.green` |
| #F7F4EC | background, icon circles | `AppColors.cream` |
| #EDF0E1 | daily intake card | `AppColors.surfaceGreen` |
| #E1E8D6 | Protein tile, Breakfast card | `AppColors.softGreen` |
| #F1E6B9 | Carbs tile, Lunch card | `AppColors.yellow` |
| #F2D7C8 | Fat tile, Snacks card | `AppColors.peach` |
| #CAD5BF | intake ring track | `AppColors.trackGreen` |
| #B9C8A6 | date button outline | `AppColors.borderGreen` |
| #B7D45A | AI chip, refresh, Add to diary | `AppColors.lime` |
| #203E30 | home indicator / dark text | `AppColors.darkGreen` |

All other colours on this frame match the palette summary in
[`../../app/ui-design-all-screens/design-notes.md`](../../app/ui-design-all-screens/design-notes.md#7-manual-export-palette).

## Typography (Estimated, PlusJakartaSans via the theme)

| Role | Size / weight (390 ref) | Wrap in |
| --- | --- | --- |
| Back / context label | 14 Bold, cream | `AppResponsive.font(context, 14)` |
| Header title | 30 ExtraBold, cream | `AppResponsive.font(context, 30)` |
| Header subtitle | 14 Regular, cream ~80% | `AppResponsive.font(context, 14)` |
| Date | 16 Bold | `font(16)` |
| Section title | 20 ExtraBold | `font(20)` |
| Card title | 16 ExtraBold | `font(16)` |
| Calories big | 32 / 28 ExtraBold | `font(32)` / `font(28)` |
| Meta / footnote | 12–13 Regular mutedGreen | `font(12)` |

## Assets

Meal photos (lunch bowl, salmon plate) — reuse the existing meal images already used by Home / Meal Details if `AppAssets` has them; outline icons map to Material icons (`rice_bowl_outlined`-like bowl, cherries → nearest Material icon or existing asset). No new asset without approval.

## States, interactions and feedback

- Default (Observed): three slots logged, Dinner empty with AI suggestion.
- Empty slot (Observed for Dinner): message + suggestion. **Needed, not shown:** an empty slot
  without a suggestion, an entirely empty day, loading, and load failure.
- Date `‹ ›` change the day (Inferred). **Needed:** behaviour for future dates.
- Tap a logged-meal card → `meal-details` (Inferred from the chevron).
- Refresh → another suggestion; "Add to diary" → logs the suggested meal. `AppToast.success`
  only when the add succeeds, `AppToast.error` on failure (async result).
- No toast for date changes (visible in UI).

## Accessibility

Date arrows need labels ("Previous day", "Next day") and 48 touch targets; meal cards are single buttons with a combined label; colour of meal cards is decorative.

## Open questions

- Current code: the screen is titled "Food diary", has a "Scan meal" action and an "Add food"
  per section, and is one 723-line file. Figma has no scan action and no per-section "Add food"
  button. Confirm whether to remove them or keep them as extra actions.
- Is the AI suggestion card shown only for the next unlogged slot, or for every empty slot?
- Ring: Figma draws only a track (no progress arc) even though 1,760/2,000 kcal is consumed.
  Home draws the same ring. Keep it as a static track (match Figma) or show progress?

## Decisions (owner-approved 2026-11-29)

| Item | Decision |
| --- | --- |
| Header "Scan meal", per-section "Add food" buttons | Removed. Each section shows a compact "+ Add food" action in place of Figma's "Your breakfast" label, and empty-slot messages are tappable; both open `food-entry` for that slot and the selected day |
| Suggestion refresh button | Omitted, as on Home (no refresh event exists) |
| Calorie ring | Same as Home: progress arc on the `trackGreen` track |
| AI suggestion | Shown only on today, under the slot named by its tag ("For dinner", "Smart snack"…), while that slot is empty. "Add to diary" saves id `diary-suggestion-<date>-<slot>` (one entry per day and slot) |
| Header height | `MealFlowHeader(bodyHeight: 140)` — matches Figma's 184 total within 1 px |

Visual comparison: renders in `build/visual_review/meals/view-in-diary/`
(320×568, 390×844, 430×932, text 1.3, full). Header, date row, intake card and
meal cards are within 1–4 px of the reference; sections sit up to 6 px lower
because the "+ Add food" action keeps a 48 px touch target.
