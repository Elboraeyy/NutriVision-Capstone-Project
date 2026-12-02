import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision_capstone_project/features/meals/presentation/bloc/meals_bloc.dart';
import 'package:nutrivision_capstone_project/features/meals/data/models/scanned_meal_mapper.dart';
import 'package:nutrivision_capstone_project/app/router/app_router.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/presentation/screens/ai_conversation_screen.dart';
import 'package:nutrivision_capstone_project/features/home/presentation/screens/home_screen.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/presentation/screens/ai_plan_generate_screen.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/presentation/screens/meal_plan_screen.dart';
import 'package:nutrivision_capstone_project/core/widgets/app_meal_suggestion_card.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/screens/add_food_entry_screen.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/screens/food_diary_screen.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/screens/meal_details_screen.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/screens/meal_screen.dart';
import 'package:nutrivision_capstone_project/features/onboarding/presentation/screens/allergies_screen.dart';
import 'package:nutrivision_capstone_project/features/onboarding/presentation/screens/daily_targets_screen.dart';
import 'package:nutrivision_capstone_project/features/onboarding/presentation/screens/food_preferences_screen.dart';
import 'package:nutrivision_capstone_project/features/onboarding/presentation/screens/goal_screen.dart';
import 'package:nutrivision_capstone_project/features/onboarding/presentation/screens/your_profile_screen.dart';
import 'package:nutrivision_capstone_project/features/profile/presentation/screens/goals_preferences_screen.dart';
import 'package:nutrivision_capstone_project/features/profile/presentation/screens/notifications_settings_screen.dart';
import 'package:nutrivision_capstone_project/features/profile/presentation/screens/privacy_data_screen.dart';
import 'package:nutrivision_capstone_project/features/profile/presentation/screens/profile_screen.dart';
import 'package:nutrivision_capstone_project/features/recommendations/presentation/screens/discover_screen.dart';
import 'package:nutrivision_capstone_project/features/recommendations/presentation/screens/recipe_details_screen.dart';
import 'package:nutrivision_capstone_project/main.dart';

import 'fakes/meal_scan_fakes.dart';

void _setPhoneViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

Future<void> _flushUi(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 40)),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _launchRoute(WidgetTester tester, String location) async {
  SharedPreferences.setMockInitialValues({});
  _setPhoneViewport(tester);
  AppRouter.router.go(location);
  await tester.pumpWidget(const NutriVisionApp());
  await _flushUi(tester);
}

void main() {
  testWidgets(
    'SplashScreen resolves cold boot to Welcome and destination=home to Home without sticking',
    (tester) async {
      await _launchRoute(tester, '/splash');
      await tester.pump(const Duration(milliseconds: 1300));
      await _flushUi(tester);

      expect(find.text('Eat well. Feel good.'), findsOneWidget);

      AppRouter.router.go('/splash?destination=home');
      await _flushUi(tester);
      await tester.pump(const Duration(milliseconds: 1300));
      await _flushUi(tester);

      expect(find.byType(HomeScreen), findsOneWidget);
    },
  );

  testWidgets('Password reset dialog sends a reset link by email', (
    tester,
  ) async {
    await _launchRoute(tester, '/sign-in');

    await tester.ensureVisible(find.text('Forgot password?'));
    await tester.tap(find.text('Forgot password?'));
    await _flushUi(tester);

    expect(find.text('Reset password'), findsOneWidget);
    expect(find.text('Send link'), findsOneWidget);
    expect(find.text('New password'), findsNothing);
    await tester.tap(find.text('Cancel'));
    await _flushUi(tester);
  });

  testWidgets(
    '5-step onboarding completes Goal -> Profile -> Preferences -> Allergies -> Targets -> Home',
    (tester) async {
      await _launchRoute(tester, '/onboarding/goal');

      expect(find.byType(GoalScreen), findsOneWidget);
      expect(find.text('STEP 1 OF 5'), findsOneWidget);
      await tester.ensureVisible(find.text('Lose Weight'));
      await tester.tap(find.text('Lose Weight'));
      await _flushUi(tester);
      await tester.ensureVisible(find.text('Continue'));
      await tester.tap(find.text('Continue'));
      await _flushUi(tester);

      expect(find.byType(YourProfileScreen), findsOneWidget);
      expect(find.text('STEP 2 OF 5'), findsOneWidget);
      await tester.ensureVisible(find.text('Skip profile details'));
      await tester.pump();
      await tester.tap(find.text('Skip profile details'));
      await _flushUi(tester);

      expect(find.byType(FoodPreferencesScreen), findsOneWidget);
      expect(find.text('STEP 3 OF 5'), findsOneWidget);
      await tester.ensureVisible(find.text('Continue').last);
      await tester.tap(find.text('Continue').last);
      await _flushUi(tester);

      expect(find.byType(AllergiesScreen), findsOneWidget);
      expect(find.text('STEP 4 OF 5'), findsOneWidget);
      await tester.ensureVisible(find.text('Continue to daily targets'));
      await tester.tap(find.text('Continue to daily targets'));
      await _flushUi(tester);

      expect(find.byType(DailyTargetsScreen), findsOneWidget);
      expect(find.text('STEP 5 OF 5'), findsOneWidget);
      await tester.ensureVisible(find.text('Save & go to Home'));
      await tester.pump();
      await tester.tap(find.text('Save & go to Home'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1300));
      await _flushUi(tester);
      await tester.pump(const Duration(seconds: 3));

      expect(find.byType(HomeScreen), findsOneWidget);
    },
  );

  testWidgets('Home -> AddFoodEntry -> Make it your meal -> Meal details -> '
      'MealSavedSheet -> FoodDiary flow works', (tester) async {
    await _launchRoute(tester, '/home');

    expect(find.byType(HomeScreen), findsOneWidget);
    await tester.ensureVisible(find.text('Log food manually'));
    await tester.tap(find.text('Log food manually'));
    await _flushUi(tester);

    expect(find.byType(AddFoodEntryScreen), findsOneWidget);
    expect(find.text('Meals'), findsOneWidget);
    expect(find.textContaining('Favorites'), findsOneWidget);

    await tester.ensureVisible(find.text('Edit entry'));
    await tester.tap(find.text('Edit entry'));
    await _flushUi(tester);

    expect(find.byType(MealScreen), findsOneWidget);
    await tester.ensureVisible(find.text('Review meal details'));
    await tester.tap(find.text('Review meal details'));
    await _flushUi(tester);

    expect(find.byType(MealDetailsScreen), findsOneWidget);
    await tester.ensureVisible(find.text('Confirm & save'));
    await tester.tap(find.text('Confirm & save'));
    await _flushUi(tester);

    expect(find.text('Meal saved to diary'), findsOneWidget);
    expect(find.text('View in diary'), findsOneWidget);
    await tester.tap(find.text('View in diary'));
    await _flushUi(tester);

    expect(find.byType(FoodDiaryScreen), findsOneWidget);
    expect(find.text('Your food diary'), findsOneWidget);
    expect(find.text('Breakfast'), findsOneWidget);
  });

  testWidgets(
    'Meal Plan generate, Discover category chips & AI Conversation flow',
    (tester) async {
      await _launchRoute(tester, '/meal-plan');

      expect(find.byType(MealPlanScreen), findsOneWidget);
      // The Weekly Meal Plan entry point was removed.
      expect(find.text('Weekly Meal Plan'), findsNothing);
      await tester.tap(find.text('Generate plan'));
      await _flushUi(tester);

      expect(find.byType(AiPlanGenerateScreen), findsOneWidget);
      // 7-day generation stays available on AI Plan Generate.
      expect(find.bySemanticsLabel('Plan duration 7 days'), findsOneWidget);

      AppRouter.router.go('/discover');
      await _flushUi(tester);
      expect(find.byType(DiscoverScreen), findsOneWidget);

      await tester.tap(find.text('High Protein'));
      await _flushUi(tester);
      await tester.tap(find.text('All'));
      await _flushUi(tester);

      // "Chat with AI" floats above the navigation; no scrolling needed.
      await tester.tap(find.text('Chat with AI'));
      await _flushUi(tester);

      expect(find.byType(AiConversationScreen), findsOneWidget);
      await tester.tap(find.text("What's for dinner?"));
      await _flushUi(tester);
      await _flushUi(tester);

      // The AI suggestion card opens its recipe.
      final suggestion = find.byType(AppMealSuggestionCard).first;
      await tester.runAsync(
        () => Scrollable.ensureVisible(
          tester.element(suggestion),
          alignment: 0.3,
        ),
      );
      await tester.pump();
      await tester.tap(
        find.descendant(of: suggestion, matching: find.byType(Text)).at(2),
      );
      await _flushUi(tester);

      expect(find.byType(RecipeDetailsScreen), findsOneWidget);
    },
  );

  testWidgets(
    'Profile & Settings suite navigation, preferences, notifications, privacy export & sign-out dialog',
    (tester) async {
      await _launchRoute(tester, '/profile');

      expect(find.byType(ProfileScreen), findsOneWidget);
      expect(find.text('Goals & Dietary Preferences'), findsOneWidget);
      expect(find.text('Notifications Settings'), findsOneWidget);
      expect(find.text('Privacy & Data Management'), findsOneWidget);
      expect(find.text('Sign out'), findsOneWidget);

      await tester.tap(find.text('Goals & Dietary Preferences'));
      await _flushUi(tester);
      expect(find.byType(GoalsPreferencesScreen), findsOneWidget);
      await tester.ensureVisible(find.text('Save changes'));
      await tester.tap(find.text('Save changes'));
      await _flushUi(tester);
      await tester.pump(const Duration(seconds: 3));
      expect(find.byType(ProfileScreen), findsOneWidget);

      await tester.tap(find.text('Notifications Settings'));
      await _flushUi(tester);
      expect(find.byType(NotificationsSettingsScreen), findsOneWidget);
      await tester.ensureVisible(find.text('Save changes'));
      await tester.tap(find.text('Save changes'));
      await _flushUi(tester);
      await tester.pump(const Duration(seconds: 3));
      expect(find.byType(ProfileScreen), findsOneWidget);

      await tester.tap(find.text('Privacy & Data Management'));
      await _flushUi(tester);
      expect(find.byType(PrivacyDataScreen), findsOneWidget);
      expect(find.text('Open food diary'), findsOneWidget);

      await tester.ensureVisible(find.text('Request data export'));
      await tester.tap(find.text('Request data export'));
      await _flushUi(tester);
      expect(find.text('Your NutriVision export'), findsOneWidget);
      await tester.tap(find.text('Done'));
      await _flushUi(tester);

      await tester.ensureVisible(find.text('Clear food & water logs'));
      await tester.tap(find.text('Clear food & water logs'));
      await _flushUi(tester);
      expect(find.text('Confirm log deletion'), findsOneWidget);

      AppRouter.router.go('/profile');
      await _flushUi(tester);
      await tester.ensureVisible(find.text('Sign out'));
      await tester.tap(find.text('Sign out'));
      await _flushUi(tester);

      expect(
        find.textContaining('Your data and preferences will be saved'),
        findsOneWidget,
      );
      expect(find.text('Cancel'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await _flushUi(tester);
    },
  );

  testWidgets(
    'a scanned meal estimate reaches Make it your meal, then Meal details saves',
    (tester) async {
      _setPhoneViewport(tester);
      SharedPreferences.setMockInitialValues({});
      AppRouter.router.go('/home');

      await tester.pumpWidget(const NutriVisionApp());
      await _flushUi(tester);

      // The estimate a photo scan would have produced, then the review step
      // the Analyzing screen leads to (the scan itself is covered by
      // home_scan_flow_test.dart).
      tester
          .element(find.byType(Scaffold).first)
          .read<MealsBloc>()
          .add(
            MealScanResultReady(ScannedMealMapper.fromJson(chickenBowlScan())!),
          );
      await _flushUi(tester);
      AppRouter.router.pushNamed(
        'meal-review',
        queryParameters: {'mode': 'scan'},
      );
      await _flushUi(tester);

      expect(find.byType(MealScreen), findsOneWidget);
      await tester.ensureVisible(find.text('Review meal details'));
      await tester.tap(find.text('Review meal details'));
      await _flushUi(tester);

      expect(find.byType(MealDetailsScreen), findsOneWidget);
      expect(find.text('Confirm & save'), findsOneWidget);
      expect(find.text('Delete meal'), findsOneWidget);

      await tester.ensureVisible(find.text('Confirm & save'));
      await tester.tap(find.text('Confirm & save'));
      await _flushUi(tester);

      expect(find.text('Meal saved to diary'), findsOneWidget);
      expect(find.text('View in diary'), findsOneWidget);
    },
  );
}
