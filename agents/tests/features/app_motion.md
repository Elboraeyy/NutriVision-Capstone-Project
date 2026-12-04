# App motion (owner request, 2026-12-04)

Goal: the app should feel premium through short, consistent animations.
All motion lives in `lib/core/widgets/app_motion.dart` and is skipped when
the system asks for reduced motion (`MediaQuery.disableAnimations`).

| Effect | Widget | Where |
| --- | --- | --- |
| Sections fade and rise in one after another (420 ms, 60 ms stagger, at most 8 steps) | `AppEntrance` / `AppEntrance.list` | Home sections, Progress and Insights cards (not the nutrition card, which is measured for pinning), Diary, Meal plan, Discover |
| Press: shrinks to 97–98 % while a finger is down, springs back | `AppPressable` (listens only) | `AppPrimaryPillButton`, `AppActionButton`, `AppMealSuggestionCard`, Home Scan/Log buttons and meal card, Discover recipe cards, Diary meal cards, planned meal cards |
| Rings and bars fill from zero and move smoothly (700 ms) | `AppAnimatedProgress` | Home calorie ring, macro bars, compact card; Diary ring and bars; Meal saved sheet; Meal plan bars; Progress bars and compact summary |
| Calories count to the new total when a meal is logged (not while data first loads) | `AppAnimatedCount` | Home "kcal consumed" |
| Page transitions: fade and slide in; the page underneath drifts left and dims | `_smoothPage`, `_tabTransitionPage`, `_underneath` in `app_router.dart` | All routes, now also Welcome, Sign in/up, Scan, Analyzing, Review |

Screen readers get entering content at once (`alwaysIncludeSemantics`).

Tests: `test/core/app_motion_test.dart` (entrance timing and stagger,
reduced motion, press scale with the tap still delivered, progress fill,
count-up and the jump from 0). The full suite passes with the effects on.
Render: `build/visual_review/c/home-entering.png`, `home-done.png`.
