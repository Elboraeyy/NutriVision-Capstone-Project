# UI Design – All Screens (page inventory)

```text
Figma file key: dEEUDD8LRXORixaknFbKe2
Node ID: 206:1342
Frame: UI Design - All Screens (page / canvas, 33 top-level frames, all 390 wide)
Fetched: 2026-11-29
Status: analyzed
```

This is a page-level analysis. The shared link points to the whole Figma page,
not one screen, so no single frame is treated as the implementation reference
yet. Per-frame notes go in `docs/figma/<feature>/<frame-slug>/` once a frame is
selected.

Labels used below: **Confirmed** (supported by Figma metadata or project code),
**Inferred** (interpretation), **Proposed** (recommendation), **Needs
clarification**.

## 1. Figma calls used

| Call | Result |
| --- | --- |
| `create_session` | OK |
| `get_metadata` on `206:1342` | Full page structure (≈257 KB of XML): names, types, positions, sizes only |
| `get_variable_defs` on `206:1342` | Refused: a page cannot be queried |
| `get_variable_defs` on Home `206:7848` | `{}`: no Figma variables bound (saved as `variables.json`) |

Not fetched yet: `get_design_context` and `get_screenshot` for any frame.
That means real text, colors, fonts, radii, shadows, icons and images are
**not** known for any frame. Metadata only gives geometry and layer names.

## 2. Frame inventory and code mapping

The frame-to-code mapping is **Confirmed** from frame names, section names and
the existing routes and screens. Whether each screen visually matches its
frame is **not verified**.

| # | Figma frame (ID, size) | Feature | Route | Existing code |
| --- | --- | --- | --- | --- |
| 1 | Splash (206:5741, 390×900) | splash | `splash` | `splash/presentation/screens/splash_screen.dart` |
| 2 | Welcome (206:5696, 390×900) | welcome | `welcome` | `welcome/presentation/screens/welcome_screen.dart` |
| 3 | Sign Up (206:5632, 390×900) | auth | `sign-up` | `auth/presentation/screens/sign_up_screen.dart` |
| 4 | Sign In (206:5590, 390×900) | auth | `sign-in` | `auth/presentation/screens/sign_in_screen.dart` |
| 5 | Your Goal (206:5513, 390×900) | onboarding | `onboarding-goal` | `onboarding/.../goal_screen.dart` |
| 6 | Food Preferences (206:5440, 390×960) | onboarding | `food-preferences` | `onboarding/.../food_preferences_screen.dart` |
| 7 | Allergies (206:5372, 390×960) | onboarding | `allergies` | `onboarding/.../allergies_screen.dart` |
| 8 | Home (206:7848, 390×1103) | home | `home` | `home/presentation/screens/home_screen.dart` |
| 9 | Camera Scanner (206:7802, 390×844) | meals | `meal-scan` | `meals/.../camera_scanner_screen.dart` |
| 10 | Analyzing Meal (206:7773, 390×844) | meals | `meal-analyzing` | `meals/.../analyzing_meal_screen.dart` |
| 11 | Meal Details (206:6964, 390×1471) | meals | `meal-details` | `meals/.../meal_details_screen.dart` |
| 12 | Edit Entry (206:7560, 390×1325) | meals | `meal-review` | `meals/.../meal_screen.dart` |
| 13 | Popup Confirmation (206:7452, 390×844) | meals | sheet | `meals/presentation/widgets/meal_saved_sheet.dart` |
| 14 | Add Manually (206:7112, 390×844) | meals | `food-entry` | `meals/.../add_food_entry_screen.dart` |
| 15 | Water Tracker (206:8344, 390×900) | water_tracker | `water-tracker` | `water_tracker/.../water_tracker_screen.dart` |
| 16 | View In diary (206:7319, 390×1645) | meals | `food-diary` | `meals/.../food_diary_screen.dart` |
| 17 | Meal Plan (206:5249, 390×1169) | meal_plan | `meal-plan` | `meal_plan/.../meal_plan_screen.dart` |
| 18 | Edit Meal Plan (206:5118, 390×1680) | meal_plan | `edit-meal-plan` | `meal_plan/.../edit_meal_plan_screen.dart` |
| 19 | Discover (206:8691, 390×1012) | recommendations | `discover` (variant) | `recommendations/.../discover_screen.dart` |
| 20 | AI Plan Generate (206:4892, 390×2777) | meal_plan | `ai-plan-generate` | `meal_plan/.../ai_plan_generate_screen.dart` |
| 21 | Discover Home (206:6851, 390×1154) | recommendations | `discover` | `recommendations/.../discover_screen.dart` |
| 22 | Recipe Search & Filters (206:6745, 390×1035) | recommendations | `recipe-search` | `recommendations/.../recipe_search_screen.dart` |
| 23 | Saved Recipes (206:6540, 390×1052) | recommendations | `saved-recipes` | `recommendations/.../saved_recipes_screen.dart` |
| 24 | AI Conversation (206:6461, 390×1179) | ai_assistant | `ai-chat` | `ai_assistant/.../ai_conversation_screen.dart` |
| 25 | Recipe Details (206:6617, 390×1869) | recommendations | `recipe-details` | `recommendations/.../recipe_details_screen.dart` |
| 26 | Popup Confirmation 2 (206:8301, 390×748) | recommendations | sheet | bottom sheet in `recommendations/presentation/widgets/recipe_details_widgets.dart` (≈ line 1046) |
| 27 | Progress (206:6306, 390×1111) | progress | `progress` | `progress/.../progress_screen.dart` |
| 28 | Insights (206:6202, 390×1135) | progress | `insights` | `progress/.../insights_screen.dart` |
| 29 | Profile & Settings (206:6091, 390×836) | profile | `profile` | `profile/.../profile_screen.dart` |
| 30 | Notifications Settings (206:5840, 390×1159) | profile | `profile-notifications` | `profile/.../notifications_settings_screen.dart` |
| 31 | Goals & Dietary Preferences (206:5938, 390×1646) | profile | `profile-preferences` | `profile/.../goals_preferences_screen.dart` |
| 32 | Privacy & Data Management (206:5750, 390×1142) | profile | `profile-privacy` | `profile/.../privacy_data_screen.dart` |
| 33 | Sign out confirmation dialog (206:8432, 390×304) | profile | dialog | `profile/presentation/widgets/sign_out_dialog.dart` |

**Code screens with no frame on this page (Confirmed):**
`onboarding/.../your_profile_screen.dart` (`onboarding-profile`),
`onboarding/.../daily_targets_screen.dart` (`daily-targets`) and
`meal_plan/.../weekly_meal_plan_screen.dart` (`weekly-meal-plan`).
`onboarding_screen.dart` is a barrel export, not a screen.

## 3. How related frames fit together

- **Discover (206:8691) and Discover Home (206:6851)** have the same layer
  structure and text layers (Confirmed). Discover adds a `chevron-left` back
  control, and its bottom area is 23 high instead of 93, so it has no bottom
  navigation bar (Confirmed). *Inferred:* Discover is the version opened by
  pushing from another screen; Discover Home is the bottom-tab version.
  `discover_widgets.dart` already has a `chevron_left` back control
  (Confirmed). *Proposed reference:* Discover Home for the tab, with Discover as
  a pushed variant. *Needs clarification:* which flow opens the pushed variant.
- **Popup Confirmation (206:7452)** is the "meal saved" bottom sheet: success
  header, meal macros, day totals, next steps (Confirmed from layer names). It
  maps to `meal_saved_sheet.dart`, which commit `b29ac71` aligned with Figma.
- **Popup Confirmation 2 (206:8301)** is a recipe → plan/diary sheet: recipe
  card, nutrition chips, meal occasion, meal time, `calendar-plus` action
  (Confirmed from layer names). It maps to the bottom sheet in
  `recipe_details_widgets.dart`.
- **Edit Entry (206:7560)** is the review/edit form for a scanned or logged
  meal: name, occasion, time, editable foods with portion and unit, nutrition
  summary, save (Confirmed). It maps to `MealScreen` (`meal-review`).
- **Meal Plan (206:5249)** contains `Week selection`, `Date navigation` and
  `Selected day meals` (Confirmed). *Needs clarification:* whether
  `WeeklyMealPlanScreen` should follow this frame or is meant to be a separate
  screen with no design yet.

## 4. Design consistency findings

### Structure (all Confirmed from metadata)

1. **No components, variables or styles.** The page has 1,378 frames, 947
   text layers, 143 rectangles, 122 vectors and 16 ellipses, but **zero
   component instances**. The Home frame has no bound variables. Shared
   elements (header, status bar, bottom navigation, recipe card, macro tile)
   are redrawn in every frame, so frames can drift apart without anyone
   noticing.
2. **Nine different header heights**, plus five names for the header layer:
   | Height | Name | Frames |
   | --- | --- | --- |
   | 236 | Screen header | Sign In, Sign Up, Your Goal, Food Preferences, Allergies |
   | 207 | Screen header | Meal Plan, AI Plan Generate |
   | 201 | Screen header | Notifications, Goals & Dietary Preferences, Privacy & Data |
   | 185 | Welcome header | Welcome |
   | 184 | Flow header | Meal Details, Add Manually, View In diary |
   | 177 | Flow header | Edit Entry, Analyzing Meal, Camera Scanner |
   | 174 | Screen header | Edit Meal Plan |
   | 171–172 | Assistant / Discover header | AI Conversation, Discover screens |
   | 169 / 154 | Screen header | Profile / Progress, Insights, Water Tracker |
3. **Three bottom-area patterns.**
   - `Navigation area` 93 high: the bottom tab bar.
   - `Navigation area` 23–27 high: a home indicator only, despite the name (Discover, AI Plan Generate, Edit Meal Plan).
   - `Home indicator area` 24–32 high.
   - Home alone uses `Floating bottom navigation` (60 high) plus a separate home indicator.
4. **Status bar drawn in every frame.** A fake time and device status are
   part of each header. The app uses the real system status bar via
   `AppSystemUi` and safe areas.
5. **Mixed frame heights for one-screen frames:** 844 for flows and sheets, 900
   for auth, onboarding and water, 960 for two onboarding steps. All widths are
   390, which matches the `AppResponsive` reference, so no size conversion is
   needed.
6. **Geometry mistakes.**
   - *Notifications Settings:* `Navigation area` sits at y=201, between the header and the content (y=294), while every other frame puts it at the bottom. *Inferred:* accidental.
   - *Water Tracker:* `Hydration content` runs from y=154 to y=1018, past the 900-high frame, and overlaps `Navigation area` (y=807–900). *Inferred:* the frame wasn't resized after the content grew.
   - *Splash:* its only child is named `Welcome header` but is 998 high, taller than the frame. *Inferred:* copied from Welcome and not renamed.
7. **Naming problems.**
   - Leading spaces in four names: " Progress", " Insights", " AI Conversation", " Goals & Dietary Preferences".
   - Inconsistent casing: "View In diary".
   - Names that don't say what the frame is: "Popup Confirmation 2".
   - Text layers named by role ("Title", "Description", "Label", "Destination"), so the copy is only visible through `get_design_context`.
8. **AI Plan Generate is 2,777 high**, a single very long scroll (Confirmed).
   *Proposed:* review in the frame-level pass whether its sections should
   collapse or be split into steps.

### Matching evidence in the code (Confirmed)

- Only 3 screens use the shared `AppGreenHeader` (sign in, sign up, welcome).
  16 feature files define their own header widgets, which mirrors the header
  inconsistency in Figma.
- About 25 hard-coded colors outside `AppColors` exist in feature widgets
  (from the 2026-11-29 architecture audit).

### Proposed corrections (none applied)

- **P1. Header families.** Settle on a few header families (for example
  auth/onboarding, tab root, pushed flow) with one height each, backed by
  `AppGreenHeader` parameters. This changes existing features, which the
  current owner decisions forbid without explicit approval.
- **P2. Figma components.** Turn header, bottom navigation, recipe card, macro
  tile and buttons into Figma components, and the palette into variables, so
  the file becomes the single source again. This is work for the designer in
  Figma; this project only reads Figma.
- **P3. Frame fixes.** Fix the Notifications navigation placement, the Water
  Tracker frame height, the Splash layer name, leading spaces and "Popup
  Confirmation 2" (rename to "Recipe → Plan sheet").
- **P4. Baseline frame.** Treat 390×844 as the baseline for one-screen frames,
  matching `AppResponsive`.

## 5. What can't be determined yet

- Exact colors, typography, radii, shadows, icons, images and copy for any
  frame (needs `get_design_context` per frame).
- Whether each implemented screen matches its frame (needs the frame
  reference and local renders).
- Whether the code-only screens (Your Profile, Daily Targets, Weekly Meal
  Plan) exist in another Figma page or file.
- Which flow opens the pushed Discover variant.
- Which frame or frames to treat as the implementation target for this task.

## 6. Manual export inventory (2026-11-29)

The Figma MCP monthly quota ran out on 2026-11-29. The owner then exported
every frame as a 2x PNG into `figma-exports/` (33 files, originals kept
untouched). Each export was matched to its frame by name and by size: every
export is exactly 2× its frame, except five frames whose bottom-navigation
shadow extends past the frame (see below). There are no duplicates and no
missing frames.

| # | Frame (node) | Export file | Reference in `docs/figma/` | Notes status |
| --- | --- | --- | --- | --- |
| 1 | Splash (206:5741) | `Splash.png` | `splash/splash/reference.png` | implemented |
| 2 | Welcome (206:5696) | `Welcome.png` | `welcome/welcome/reference.png` | implemented |
| 3 | Sign Up (206:5632) | `Sign Up.png` | `auth/sign-up/reference.png` | implemented |
| 4 | Sign In (206:5590) | `Sign In.png` | `auth/sign-in/reference.png` | implemented |
| 5 | Your Goal (206:5513) | `Your Goal.png` | `onboarding/your-goal/reference.png` | implemented |
| 6 | Food Preferences (206:5440) | `Food Preferences.png` | `onboarding/food-preferences/reference.png` | implemented |
| 7 | Allergies (206:5372) | `Allergies.png` | `onboarding/allergies/reference.png` | implemented |
| 8 | Home (206:7848) | `Home.png` | `home/home/reference.png` (MCP) + `export@2x.png` | implemented |
| 9 | Camera Scanner (206:7802) | `Camera Scanner.png` | `meals/camera-scanner/reference.png` (MCP) + `export@2x.png` | implemented |
| 10 | Analyzing Meal (206:7773) | `Analyzing Meal.png` | `meals/analyzing-meal/reference.png` (MCP) + `export@2x.png` | implemented |
| 11 | Meal Details (206:6964) | `Meal Details.png` | `meals/meal-details/reference.png` | implemented |
| 12 | Edit Entry (206:7560) | `Edit Entry.png` | `meals/edit-entry/reference.png` | implemented |
| 13 | Popup Confirmation (206:7452) | `Popup Confirmation.png` | `meals/popup-confirmation/reference.png` | implemented |
| 14 | Add Manually (206:7112) | `Add Manually.png` | `meals/add-manually/reference.png` | implemented |
| 15 | Water Tracker (206:8344) | `Water Tracker.png` | `water_tracker/water-tracker/reference.png` (MCP) + `export@2x.png` | implemented |
| 16 | View In diary (206:7319) | `View In diary.png` | `meals/view-in-diary/reference.png` | implemented |
| 17 | Meal Plan (206:5249) | `Meal Plan.png` | `meal_plan/meal-plan/reference.png` | implemented |
| 18 | Edit Meal Plan (206:5118) | `Edit Meal Plan.png` | `meal_plan/edit-meal-plan/reference.png` | implemented |
| 19 | Discover (206:8691) | `Discover.png` | `recommendations/discover/reference.png` | deferred (no flow opens it; re-verified 2026-11-29) |
| 20 | AI Plan Generate (206:4892) | `AI Plan Generate.png` | `meal_plan/ai-plan-generate/reference.png` | implemented |
| 21 | Discover Home (206:6851) | `Discover Home.png` | `recommendations/discover-home/reference.png` | implemented |
| 22 | Recipe Search & Filters (206:6745) | `Recipe Search & Filters.png` | `recommendations/recipe-search-filters/reference.png` | implemented |
| 23 | Saved Recipes (206:6540) | `Saved Recipes.png` | `recommendations/saved-recipes/reference.png` | implemented |
| 24 | AI Conversation (206:6461) | `AI Conversation.png` | `ai_assistant/ai-conversation/reference.png` | implemented |
| 25 | Recipe Details (206:6617) | `Recipe Details.png` | `recommendations/recipe-details/reference.png` | implemented |
| 26 | Popup Confirmation 2 (206:8301) | `Popup Confirmation 2.png` | `recommendations/popup-confirmation-2/reference.png` | implemented |
| 27 | Progress (206:6306) | `Progress.png` | `progress/progress/reference.png` | implemented |
| 28 | Insights (206:6202) | `Insights.png` | `progress/insights/reference.png` | implemented |
| 29 | Profile & Settings (206:6091) | `Profile & Settings.png` | `profile/profile-settings/reference.png` | implemented |
| 30 | Notifications Settings (206:5840) | `Notifications Settings.png` | `profile/notifications-settings/reference.png` | implemented |
| 31 | Goals & Dietary Preferences (206:5938) | `Goals & Dietary Preferences.png` | `profile/goals-dietary-preferences/reference.png` | implemented |
| 32 | Privacy & Data Management (206:5750) | `Privacy & Data Management.png` | `profile/privacy-data-management/reference.png` | implemented |
| 33 | Sign out confirmation dialog (206:8432) | `Conditional dialog · Sign out confirmation.png` | `profile/sign-out-confirmation/reference.png` | implemented |

**Oversized exports (Observed).** Meal Plan, Discover Home, Recipe Search &
Filters, Saved Recipes and Recipe Details export 836 px wide (418 at 1x) and
3 px taller, because the floating navigation shadow extends past the frame. The
frame starts at x = 14 (1x); subtract 14 when measuring.

**Transparency (Observed).** The two popup frames have a black scrim at 40%
alpha. The sign-out dialog frame is transparent around the dialog.

**Figma copy defects found in the exports:** "Est. 450 kca" and "Add available
foodsd" (AI Plan Generate); the Profile icon in the Recipe Details bottom
navigation renders as a small circle; Notifications Settings draws its bottom
navigation under the header (already listed above).

## 7. Manual export palette

Dominant colours were sampled from every export. Every surface colour matches
an existing `AppColors` token exactly or within a small rounding difference:

| Sampled | Token |
| --- | --- |
| #2A5240 | `AppColors.green` (headers, primary pills, selected chips) |
| #203E30 | `AppColors.darkGreen` (text, home indicator, bar fills) |
| #F7F4EC | `AppColors.cream` (background, sheets) |
| #EDF0E1 | `AppColors.surfaceGreen` (cards) |
| #E1E8D6 | `AppColors.softGreen` (Protein tile, softer cards) |
| #F1E6B9 | `AppColors.yellow` (Carbs tile, warnings, lunch card) |
| #F2D7C8 | `AppColors.peach` (Fat tile, allergy / snack card) |
| #B7D45A | `AppColors.lime` (accents, CTA labels and circles) |
| #B9C8A6 | `AppColors.borderGreen` (outlines) |
| #CAD5BF | `AppColors.trackGreen` (tracks, rings) |
| #FFFFFF | `Colors.white` (search fields, chat bubbles) |
| **#C0392B** | **No token.** Sign-out red (Profile, sign-out dialog). `AppColors.errorRed` is #C64F45. *Proposed:* keep `errorRed`; adding a token needs owner approval |

Typography and spacing cannot be sampled from a PNG; per-frame notes give
estimates marked **Estimated**.
