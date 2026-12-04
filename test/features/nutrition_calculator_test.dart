import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision_capstone_project/core/storage/local_key_value_store.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/data/repositories/in_memory_ai_assistant_repository.dart';
import 'package:nutrivision_capstone_project/features/auth/data/repositories/in_memory_auth_repository.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/data/repositories/in_memory_meal_plan_repository.dart';
import 'package:nutrivision_capstone_project/features/meals/data/repositories/in_memory_meals_repository.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/logged_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/meal_food_item.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/meal_nutrition.dart';
import 'package:nutrivision_capstone_project/features/nutrition/data/repositories/in_memory_nutrition_repository.dart';
import 'package:nutrivision_capstone_project/features/onboarding/data/repositories/in_memory_onboarding_repository.dart';
import 'package:nutrivision_capstone_project/features/onboarding/domain/entities/nutrition_targets.dart';
import 'package:nutrivision_capstone_project/features/onboarding/domain/entities/onboarding_profile.dart';
import 'package:nutrivision_capstone_project/features/onboarding/domain/services/nutrition_target_calculator.dart';
import 'package:nutrivision_capstone_project/features/profile/data/repositories/in_memory_profile_repository.dart';
import 'package:nutrivision_capstone_project/features/profile/domain/entities/profile_settings.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/repositories/in_memory_recommendations_repository.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('NutritionTargetCalculator & Nutrition catalog', () {
    test('calculates distinct targets per goal and body metrics', () {
      const loseProfile = OnboardingProfile(
        goal: 'Lose weight',
        age: 28,
        heightCm: 175,
        weightKg: 82,
        gender: 'Male',
        activityLevel: 'Lightly active',
      );
      const gainProfile = OnboardingProfile(
        goal: 'Build muscle',
        age: 28,
        heightCm: 175,
        weightKg: 82,
        gender: 'Male',
        activityLevel: 'Very active',
      );

      final loseTargets = NutritionTargetCalculator.calculate(loseProfile);
      final gainTargets = NutritionTargetCalculator.calculate(gainProfile);

      expect(loseTargets.calories, lessThan(gainTargets.calories));
      // Both 1.8 g/kg since the 2026-12-04 review: losing weight needs as
      // much protein to keep muscle.
      expect(
        gainTargets.proteinGrams,
        greaterThanOrEqualTo(loseTargets.proteinGrams),
      );
      expect(gainTargets.waterMl, greaterThan(loseTargets.waterMl));
    });

    test('honors custom target override without mutating calculator rules', () {
      const override = NutritionTargets(
        calories: 2150,
        proteinGrams: 165,
        carbsGrams: 220,
        fatGrams: 68,
        waterMl: 2750,
      );
      final targets = NutritionTargetCalculator.calculate(
        const OnboardingProfile(goal: 'Lose weight', customTargets: override),
      );

      expect(targets.calories, 2150);
      expect(targets.proteinGrams, 165);
      expect(targets.waterMl, 2750);
    });

    test(
      'InMemoryNutritionRepository searches and converts food units',
      () async {
        final repo = InMemoryNutritionRepository();
        final matches = await repo.searchFoods('chicken');

        expect(matches, isNotEmpty);
        final nutrition150 = matches.first.calculateFor(150, 'g');
        final nutrition300 = matches.first.calculateFor(300, 'g');
        expect(nutrition300.calories, closeTo(nutrition150.calories * 2, 2));
      },
    );
  });

  group('Cross-feature persistence and user scoping', () {
    test(
      'persists auth, onboarding, meals, meal plans, recipes, profile, and AI chat per user',
      () async {
        final store = SharedPreferencesKeyValueStore();
        final auth = InMemoryAuthRepository();
        await auth.initialize();
        await auth.signUp(
          name: 'Amira',
          email: 'amira@example.com',
          password: 'password123',
        );

        final onboarding = InMemoryOnboardingRepository(
          store: store,
          authRepository: auth,
        );
        await onboarding.complete(
          const OnboardingProfile(
            goal: 'Lose weight',
            dietaryPreferences: {'Vegetarian'},
            favoriteFoods: {'Oats', 'Lentils'},
            allergies: {'Fish', 'Peanuts'},
            isCompleted: true,
          ),
        );

        final meals = InMemoryMealsRepository(
          store: store,
          authRepository: auth,
          seedDefaultIfEmpty: false,
        );
        await meals.saveMeal(
          LoggedMeal(
            id: 'persist-meal-1',
            name: 'Warm lentil bowl',
            category: 'Lunch',
            timeLabel: 'Today · 1:30 PM',
            servingLabel: '1 bowl',
            imageUrl: '',
            nutrition: MealNutrition.fromTotals(
              calories: 460,
              proteinGrams: 24,
              carbsGrams: 64,
              fatGrams: 11,
            ),
            foods: const [MealFoodItem(name: 'Lentils', amount: '180')],
            loggedAt: DateTime.now(),
          ),
        );

        final recs = InMemoryRecommendationsRepository(
          store: store,
          authRepository: auth,
          onboardingRepository: onboarding,
        );
        await recs.toggleSaveRecipe('sample-mediterranean-lentil-bowl');
        final recommended = await recs.getRecommendedRecipes();
        // Vegetarian diet + Fish allergy excludes salmon and chicken recipes.
        expect(
          recommended.any((r) => r.title.toLowerCase().contains('salmon')),
          isFalse,
        );
        expect(
          recommended.any((r) => r.title.toLowerCase().contains('chicken')),
          isFalse,
        );

        final mealPlan = InMemoryMealPlanRepository(
          store: store,
          authRepository: auth,
          onboardingRepository: onboarding,
          mealsRepository: meals,
          recommendationsRepository: recs,
        );
        final todayPlan = await mealPlan.getMealPlanForDate(DateTime.now());
        await mealPlan.approvePlan([todayPlan]);

        final profileRepo = InMemoryProfileRepository(
          store: store,
          authRepository: auth,
          onboardingRepository: onboarding,
          mealsRepository: meals,
          recommendationsRepository: recs,
        );
        await profileRepo.saveSettings(
          const ProfileSettings(mealReminders: false, reminderHour: 11),
        );
        final exported = await profileRepo.exportUserData();
        expect(exported['loggedMealsCount'], 1);

        final aiRepo = InMemoryAiAssistantRepository(
          store: store,
          authRepository: auth,
          onboardingRepository: onboarding,
          mealsRepository: meals,
          recommendationsRepository: recs,
        );
        final reply = await aiRepo.sendMessage(
          'What high protein vegetarian dinner should I make?',
        );
        expect(reply.text.toLowerCase(), isNot(contains('salmon')));

        // Recreate repositories using the same store/auth scope and verify persistence.
        // Session restore is Firebase's job (see firebase_auth_test.dart); the
        // local test repository stores nothing about accounts, so the same
        // account signs in again on the "restarted" app.
        final auth2 = InMemoryAuthRepository();
        await auth2.initialize();
        expect(auth2.currentUser, isNull);
        await auth2.signIn(email: 'amira@example.com', password: 'password123');
        expect(auth2.currentUser?.name, 'Amira');

        final onboarding2 = InMemoryOnboardingRepository(
          store: store,
          authRepository: auth2,
        );
        await onboarding2.initialize();
        expect(onboarding2.draft.goal, 'Lose weight');
        expect(onboarding2.draft.allergies, contains('Fish'));

        final meals2 = InMemoryMealsRepository(
          store: store,
          authRepository: auth2,
          seedDefaultIfEmpty: false,
        );
        final reloadedMeals = await meals2.getRecentMeals();
        expect(reloadedMeals, hasLength(1));
        expect(reloadedMeals.first.name, 'Warm lentil bowl');

        final recs2 = InMemoryRecommendationsRepository(
          store: store,
          authRepository: auth2,
          onboardingRepository: onboarding2,
        );
        final reloadedSaved = await recs2.getSavedRecipes();
        expect(reloadedSaved, hasLength(1));

        final profile2 = InMemoryProfileRepository(
          store: store,
          authRepository: auth2,
        );
        final reloadedSettings = await profile2.getSettings();
        expect(reloadedSettings.mealReminders, isFalse);
        expect(reloadedSettings.reminderHour, 11);

        final ai2 = InMemoryAiAssistantRepository(
          store: store,
          authRepository: auth2,
        );
        final reloadedHistory = await ai2.getHistory();
        expect(reloadedHistory, hasLength(2));

        onboarding.dispose();
        meals.dispose();
        recs.dispose();
        mealPlan.dispose();
        profileRepo.dispose();
        aiRepo.dispose();
        onboarding2.dispose();
        meals2.dispose();
        recs2.dispose();
        profile2.dispose();
        ai2.dispose();
      },
    );
  });
}
