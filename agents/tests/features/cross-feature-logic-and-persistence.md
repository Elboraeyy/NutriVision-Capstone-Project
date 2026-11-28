# Cross-Feature Logic & Persistence Test Plan

## Scope
Validates that NutriVision features share single sources of truth rather than static fixtures:
- `AuthRepository` user scope -> isolates persistence per signed-in user in `SharedPreferences`.
- `OnboardingRepository` + `NutritionTargetCalculator` -> derives calories, macros, and water target dynamically (and respects optional body metrics or custom overrides).
- `NutritionRepository` -> provides food search and macro/gram scaling across units (`g`, `ml`, `serving`, `bowl`, `cup`, `piece`, `slice`, `tbsp`, `tsp`).
- `MealsRepository` -> persists logged meals by calendar date and broadcasts `changes` to `HomeRepository`, `MealPlanRepository`, and `ProgressRepository`.
- `WaterRepository` -> syncs water goals with `OnboardingRepository` targets and broadcasts updates to `HomeRepository`.
- `RecommendationsRepository` -> filters and ranks recipes around active allergies, diets, and favorite foods; persists bookmarks per user.
- `MealPlanRepository` -> persists date-keyed daily plans, honors allergies/diets, reflects logged meal completion status, and accepts recipes/replacements.
- `ProgressRepository` -> calculates live today intake, 7-day/30-day averages over logged days only, active streak, and allergen-safe macro suggestions.
- `ProfileRepository` & `AiAssistantRepository` -> persist settings, export user data, clear user logs, and store context-aware AI chat history for upcoming UI screens.

## Executable Test Suites
- `test/features/nutrition_calculator_test.dart`: calorie/macro calculator, unit conversions, per-user persistence round-trips, allergen safety in recommendations/AI assistant, and data export.
- `test/features/home_cubit_test.dart`: clean zero state before logging + live aggregation from meals, water, onboarding, and allergen-safe suggestions.
- `test/features/progress_test.dart`: dynamic today / 7-day / 30-day analytics from logged meals and InsightsScreen range selection.
- `test/features/meal_plan_test.dart`: allergy enforcement, multi-day AI draft generation, persistence across repository instances, 7-day weekly meal plan loading, and meal plan screens.
- `test/features/meals_and_recipes_test.dart`: scan/manual meal draft editing, delete synchronization, recipe discovery/details, and router integration.
- `test/features/full_figma_flow_test.dart`: end-to-end widget & BLoC coverage for password reset, 5-step onboarding (`YourProfileScreen`, `DailyTargetsScreen`), `AddFoodEntryScreen`, `FoodDiaryScreen`, `showMealSavedConfirmation`, `WeeklyMealPlanScreen`, `AiConversationScreen`, `ProfileScreen`, `GoalsPreferencesScreen`, `NotificationsSettingsScreen`, `PrivacyDataScreen`, and `showSignOutConfirmationDialog`.
- `test/features/onboarding_cubit_test.dart`, `test/features/auth_session_cubit_test.dart`, `test/features/water_tracker_test.dart`, `test/widget_test.dart`: regression coverage across auth, onboarding, hydration, and app startup.
