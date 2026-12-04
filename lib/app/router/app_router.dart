import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/ai_assistant/presentation/screens/ai_conversation_screen.dart';
import '../../features/auth/presentation/screens/sign_in_screen.dart';
import '../../features/auth/presentation/screens/sign_up_screen.dart';
import '../../features/home/presentation/screens/home_screen.dart';
import '../../features/meal_plan/presentation/screens/ai_plan_generate_screen.dart';
import '../../features/meal_plan/presentation/screens/edit_meal_plan_screen.dart';
import '../../features/meal_plan/presentation/screens/meal_plan_screen.dart';
import '../../features/meals/domain/entities/logged_meal.dart';
import '../../features/meals/presentation/screens/add_food_entry_screen.dart';
import '../../features/meals/presentation/screens/analyzing_meal_screen.dart';
import '../../features/meals/presentation/screens/camera_scanner_screen.dart';
import '../../features/meals/presentation/screens/food_diary_screen.dart';
import '../../features/meals/presentation/screens/food_search_results_screen.dart';
import '../../features/meals/presentation/screens/meal_details_screen.dart';
import '../../features/meals/presentation/screens/meal_screen.dart';
import '../../features/onboarding/presentation/screens/allergies_screen.dart';
import '../../features/onboarding/presentation/screens/daily_targets_screen.dart';
import '../../features/onboarding/presentation/screens/food_preferences_screen.dart';
import '../../features/onboarding/presentation/screens/goal_screen.dart';
import '../../features/onboarding/presentation/screens/your_profile_screen.dart';
import '../../features/profile/presentation/screens/edit_profile_screen.dart';
import '../../features/profile/presentation/screens/goals_preferences_screen.dart';
import '../../features/profile/presentation/screens/notifications_settings_screen.dart';
import '../../features/profile/presentation/screens/privacy_data_screen.dart';
import '../../features/profile/presentation/screens/profile_screen.dart';
import '../../features/progress/presentation/screens/insights_screen.dart';
import '../../features/progress/presentation/screens/progress_screen.dart';
import '../../features/recommendations/presentation/screens/discover_screen.dart';
import '../../features/recommendations/domain/entities/recipe.dart';
import '../../features/recommendations/presentation/screens/recipe_details_screen.dart';
import '../../features/recommendations/presentation/screens/recipe_search_screen.dart';
import '../../features/recommendations/presentation/screens/saved_recipes_screen.dart';
import '../../features/splash/presentation/screens/splash_screen.dart';
import '../../features/water_tracker/presentation/screens/water_tracker_screen.dart';
import '../../features/welcome/presentation/screens/welcome_screen.dart';

/// Centralized application navigation map backed by [GoRouter].
///
/// Screens navigate through named routes rather than pushing ad-hoc
/// [MaterialPageRoute] instances directly.
abstract final class AppRouter {
  static final router = GoRouter(
    initialLocation: '/splash',
    routes: [
      GoRoute(
        path: '/splash',
        name: 'splash',
        builder: (context, state) =>
            SplashScreen(destination: state.uri.queryParameters['destination']),
      ),
      GoRoute(
        path: '/welcome',
        name: 'welcome',
        pageBuilder: (context, state) => _smoothPage(
          key: state.pageKey,
          child: WelcomeScreen(
            onSignIn: () => context.pushNamed('sign-in'),
            onSignUp: () => context.pushNamed('sign-up'),
          ),
        ),
      ),
      GoRoute(
        path: '/sign-in',
        name: 'sign-in',
        pageBuilder: (context, state) =>
            _smoothPage(key: state.pageKey, child: const SignInScreen()),
      ),
      GoRoute(
        path: '/sign-up',
        name: 'sign-up',
        pageBuilder: (context, state) =>
            _smoothPage(key: state.pageKey, child: const SignUpScreen()),
      ),
      GoRoute(
        path: '/onboarding/goal',
        name: 'onboarding-goal',
        pageBuilder: (context, state) =>
            _onboardingPage(key: state.pageKey, child: const GoalScreen()),
      ),
      GoRoute(
        path: '/onboarding/profile',
        name: 'onboarding-profile',
        pageBuilder: (context, state) => _onboardingPage(
          key: state.pageKey,
          child: const YourProfileScreen(),
        ),
      ),
      GoRoute(
        path: '/onboarding/preferences',
        name: 'food-preferences',
        pageBuilder: (context, state) => _onboardingPage(
          key: state.pageKey,
          child: const FoodPreferencesScreen(),
        ),
      ),
      GoRoute(
        path: '/onboarding/allergies',
        name: 'allergies',
        pageBuilder: (context, state) =>
            _onboardingPage(key: state.pageKey, child: const AllergiesScreen()),
      ),
      GoRoute(
        path: '/onboarding/targets',
        name: 'daily-targets',
        pageBuilder: (context, state) => _onboardingPage(
          key: state.pageKey,
          child: const DailyTargetsScreen(),
        ),
      ),
      GoRoute(
        path: '/home',
        name: 'home',
        pageBuilder: (context, state) => _tabTransitionPage(
          key: state.pageKey,
          tabIndex: 0,
          child: const HomeScreen(),
        ),
      ),
      GoRoute(
        path: '/profile',
        name: 'profile',
        pageBuilder: (context, state) => _tabTransitionPage(
          key: state.pageKey,
          tabIndex: 4,
          child: const ProfileScreen(),
        ),
      ),
      GoRoute(
        path: '/profile/edit',
        name: 'profile-edit',
        pageBuilder: (context, state) =>
            _smoothPage(key: state.pageKey, child: const EditProfileScreen()),
      ),
      GoRoute(
        path: '/profile/preferences',
        name: 'profile-preferences',
        pageBuilder: (context, state) => _smoothPage(
          key: state.pageKey,
          child: const GoalsPreferencesScreen(),
        ),
      ),
      GoRoute(
        path: '/profile/notifications',
        name: 'profile-notifications',
        pageBuilder: (context, state) => _smoothPage(
          key: state.pageKey,
          child: const NotificationsSettingsScreen(),
        ),
      ),
      GoRoute(
        path: '/profile/privacy',
        name: 'profile-privacy',
        pageBuilder: (context, state) =>
            _smoothPage(key: state.pageKey, child: const PrivacyDataScreen()),
      ),
      GoRoute(
        path: '/water-tracker',
        name: 'water-tracker',
        pageBuilder: (context, state) =>
            _smoothPage(key: state.pageKey, child: const WaterTrackerScreen()),
      ),
      GoRoute(
        path: '/meals/diary',
        name: 'food-diary',
        // The Diary is a section of the Meals tab.
        pageBuilder: (context, state) => _tabTransitionPage(
          key: state.pageKey,
          tabIndex: 1,
          child: FoodDiaryScreen(
            initialDateIso: state.uri.queryParameters['date'],
          ),
        ),
      ),
      GoRoute(
        path: '/meals/add-food',
        name: 'food-entry',
        pageBuilder: (context, state) => _smoothPage(
          key: state.pageKey,
          child: AddFoodEntryScreen(
            initialCategory: state.uri.queryParameters['category'],
            dateIso: state.uri.queryParameters['date'],
          ),
        ),
      ),
      GoRoute(
        path: '/meals/add-food/results',
        name: 'food-search-results',
        pageBuilder: (context, state) => _smoothPage(
          key: state.pageKey,
          child: FoodSearchResultsScreen(
            args: state.extra is FoodSearchResultsArgs
                ? state.extra! as FoodSearchResultsArgs
                : null,
          ),
        ),
      ),
      GoRoute(
        path: '/meals/scan',
        name: 'meal-scan',
        pageBuilder: (context, state) =>
            _smoothPage(key: state.pageKey, child: const CameraScannerScreen()),
      ),
      GoRoute(
        path: '/meals/analyzing',
        name: 'meal-analyzing',
        pageBuilder: (context, state) =>
            _smoothPage(key: state.pageKey, child: const AnalyzingMealScreen()),
      ),
      GoRoute(
        path: '/meals/review',
        name: 'meal-review',
        pageBuilder: (context, state) => _smoothPage(
          key: state.pageKey,
          child: MealScreen(mode: state.uri.queryParameters['mode']),
        ),
      ),
      GoRoute(
        path: '/meals/details',
        name: 'meal-details',
        pageBuilder: (context, state) => _smoothPage(
          key: state.pageKey,
          child: MealDetailsScreen(
            mealId: state.uri.queryParameters['id'],
            mode: state.uri.queryParameters['mode'],
            plannedMeal: state.extra is LoggedMeal
                ? state.extra! as LoggedMeal
                : null,
          ),
        ),
      ),
      GoRoute(
        path: '/recommendations/recipe',
        name: 'recipe-details',
        pageBuilder: (context, state) => _smoothPage(
          key: state.pageKey,
          child: RecipeDetailsScreen(
            recipeId: state.uri.queryParameters['id'],
            previewRecipe: state.extra is Recipe
                ? state.extra! as Recipe
                : null,
          ),
        ),
      ),
      GoRoute(
        path: '/discover',
        name: 'discover',
        pageBuilder: (context, state) => _tabTransitionPage(
          key: state.pageKey,
          tabIndex: 2,
          child: const DiscoverScreen(),
        ),
      ),
      GoRoute(
        path: '/discover/search',
        name: 'recipe-search',
        pageBuilder: (context, state) => _smoothPage(
          key: state.pageKey,
          child: RecipeSearchScreen(
            replaceMealId: state.uri.queryParameters['replaceMealId'],
            isDraftPlan: state.uri.queryParameters['isDraft'] == 'true',
          ),
        ),
      ),
      GoRoute(
        path: '/discover/saved',
        name: 'saved-recipes',
        pageBuilder: (context, state) =>
            _smoothPage(key: state.pageKey, child: const SavedRecipesScreen()),
      ),
      GoRoute(
        path: '/discover/ai-chat',
        name: 'ai-chat',
        pageBuilder: (context, state) => _smoothPage(
          key: state.pageKey,
          child: AiConversationScreen(
            initialPrompt: state.uri.queryParameters['q'],
          ),
        ),
      ),
      GoRoute(
        path: '/meal-plan',
        name: 'meal-plan',
        pageBuilder: (context, state) => _tabTransitionPage(
          key: state.pageKey,
          tabIndex: 1,
          child: const MealPlanScreen(),
        ),
      ),
      GoRoute(
        path: '/meal-plan/generate',
        name: 'ai-plan-generate',
        pageBuilder: (context, state) => _smoothPage(
          key: state.pageKey,
          child: AiPlanGenerateScreen(
            initialDurationDays:
                int.tryParse(state.uri.queryParameters['days'] ?? '') ?? 1,
          ),
        ),
      ),
      GoRoute(
        path: '/meal-plan/edit',
        name: 'edit-meal-plan',
        pageBuilder: (context, state) =>
            _smoothPage(key: state.pageKey, child: const EditMealPlanScreen()),
      ),
      GoRoute(
        path: '/progress',
        name: 'progress',
        pageBuilder: (context, state) => _tabTransitionPage(
          key: state.pageKey,
          tabIndex: 3,
          child: const ProgressScreen(),
        ),
      ),
      GoRoute(
        path: '/progress/insights',
        name: 'insights',
        pageBuilder: (context, state) =>
            _smoothPage(key: state.pageKey, child: const InsightsScreen()),
      ),
    ],
  );

  static int _lastTabIndex = 0;

  /// Smooth, directional sliding-fade transition between bottom navigation tabs.
  static CustomTransitionPage<void> _tabTransitionPage({
    required LocalKey key,
    required Widget child,
    required int tabIndex,
  }) {
    final direction = tabIndex >= _lastTabIndex ? 1.0 : -1.0;
    final isSameTab = tabIndex == _lastTabIndex;
    _lastTabIndex = tabIndex;

    return CustomTransitionPage<void>(
      key: key,
      child: child,
      transitionDuration: const Duration(milliseconds: 320),
      reverseTransitionDuration: const Duration(milliseconds: 280),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final curvedAnimation = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );

        final slideOffset = isSameTab
            ? Offset.zero
            : Offset(0.08 * direction, 0);

        return _underneath(
          secondaryAnimation,
          FadeTransition(
            opacity: curvedAnimation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: slideOffset,
                end: Offset.zero,
              ).animate(curvedAnimation),
              child: child,
            ),
          ),
        );
      },
    );
  }

  /// Gentle, smooth slide-and-fade transition for secondary screens.
  static CustomTransitionPage<void> _smoothPage({
    required LocalKey key,
    required Widget child,
  }) {
    return CustomTransitionPage<void>(
      key: key,
      child: child,
      transitionDuration: const Duration(milliseconds: 260),
      reverseTransitionDuration: const Duration(milliseconds: 220),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final curvedAnimation = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        final slideAnimation = Tween<Offset>(
          begin: const Offset(0.06, 0),
          end: Offset.zero,
        ).animate(curvedAnimation);

        return _underneath(
          secondaryAnimation,
          FadeTransition(
            opacity: curvedAnimation,
            child: SlideTransition(position: slideAnimation, child: child),
          ),
        );
      },
    );
  }

  /// A page with another opening over it drifts a little to the left and
  /// dims, so the new page feels layered on top (owner request, 2026-12-04).
  static Widget _underneath(
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: secondaryAnimation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return SlideTransition(
      position: Tween<Offset>(
        begin: Offset.zero,
        end: const Offset(-.05, 0),
      ).animate(curved),
      child: FadeTransition(
        opacity: Tween<double>(begin: 1, end: .6).animate(curved),
        child: child,
      ),
    );
  }

  static CustomTransitionPage<void> _onboardingPage({
    required LocalKey key,
    required Widget child,
  }) {
    return CustomTransitionPage<void>(
      key: key,
      child: child,
      transitionDuration: const Duration(milliseconds: 420),
      reverseTransitionDuration: const Duration(milliseconds: 320),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final curvedAnimation = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        final slideAnimation = Tween<Offset>(
          begin: const Offset(.14, 0),
          end: Offset.zero,
        ).animate(curvedAnimation);

        return FadeTransition(
          opacity: curvedAnimation,
          child: SlideTransition(position: slideAnimation, child: child),
        );
      },
    );
  }
}
