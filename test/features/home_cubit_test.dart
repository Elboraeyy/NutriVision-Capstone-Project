import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision_capstone_project/core/storage/local_key_value_store.dart';
import 'package:nutrivision_capstone_project/features/home/data/repositories/in_memory_home_repository.dart';
import 'package:nutrivision_capstone_project/features/home/domain/usecases/get_home_dashboard.dart';
import 'package:nutrivision_capstone_project/features/home/presentation/bloc/home_bloc.dart';
import 'package:nutrivision_capstone_project/features/meals/data/repositories/in_memory_meals_repository.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/logged_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/meal_food_item.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/meal_nutrition.dart';
import 'package:nutrivision_capstone_project/features/onboarding/data/repositories/in_memory_onboarding_repository.dart';
import 'package:nutrivision_capstone_project/features/onboarding/domain/entities/onboarding_profile.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/repositories/in_memory_recommendations_repository.dart';
import 'package:nutrivision_capstone_project/features/water_tracker/data/datasources/water_local_data_source.dart';
import 'package:nutrivision_capstone_project/features/water_tracker/data/repositories/water_repository_impl.dart';

void main() {
  test('starts at zero consumed calories with no seeded meals', () async {
    final store = SharedPreferencesKeyValueStore();
    final onboarding = InMemoryOnboardingRepository(store: store);
    final meals = InMemoryMealsRepository(
      store: store,
      seedDefaultIfEmpty: false,
    );
    final water = WaterRepositoryImpl(SharedPreferencesWaterLocalDataSource());
    final recs = InMemoryRecommendationsRepository(
      store: store,
      onboardingRepository: onboarding,
    );
    final repository = InMemoryHomeRepository(
      onboardingRepository: onboarding,
      mealsRepository: meals,
      waterRepository: water,
      recommendationsRepository: recs,
    );
    addTearDown(repository.dispose);

    final bloc = HomeBloc(GetHomeDashboard(repository), repository: repository);
    addTearDown(bloc.close);

    final loaded = bloc.stream.firstWhere(
      (state) => state.status == HomeStatus.loaded,
    );
    bloc.add(const HomeDashboardRequested());
    final state = await loaded;

    expect(state.status, HomeStatus.loaded);
    expect(state.dashboard?.nutrition.consumedCalories, 0);
    expect(state.dashboard?.recentMeal, isNull);
  });

  test(
    'aggregates live meals, water, profile targets, and filters allergies',
    () async {
      final store = SharedPreferencesKeyValueStore();
      final onboarding = InMemoryOnboardingRepository(store: store);
      await onboarding.complete(
        const OnboardingProfile(
          goal: 'Build muscle',
          age: 26,
          heightCm: 178,
          weightKg: 75,
          gender: 'Male',
          activityLevel: 'Moderately active',
          allergies: {'Fish'},
          isCompleted: true,
        ),
      );
      final meals = InMemoryMealsRepository(
        store: store,
        seedDefaultIfEmpty: false,
      );
      final now = DateTime.now();
      await meals.saveMeal(
        LoggedMeal(
          id: 'm_test_1',
          name: 'Grilled chicken rice bowl',
          category: 'Lunch',
          timeLabel: 'Today · 1:00 PM',
          servingLabel: '1 bowl',
          imageUrl: '',
          nutrition: MealNutrition.fromTotals(
            calories: 640,
            proteinGrams: 52,
            carbsGrams: 68,
            fatGrams: 14,
          ),
          foods: const [MealFoodItem(name: 'Grilled chicken', amount: '200')],
          loggedAt: now,
        ),
      );

      final water = WaterRepositoryImpl(
        SharedPreferencesWaterLocalDataSource(),
        onboardingRepository: onboarding,
      );
      await water.addWater(500);

      final recs = InMemoryRecommendationsRepository(
        store: store,
        onboardingRepository: onboarding,
      );
      final repository = InMemoryHomeRepository(
        onboardingRepository: onboarding,
        mealsRepository: meals,
        waterRepository: water,
        recommendationsRepository: recs,
      );
      addTearDown(repository.dispose);

      final bloc = HomeBloc(
        GetHomeDashboard(repository),
        repository: repository,
      );
      addTearDown(bloc.close);

      bloc.add(const HomeDashboardRequested());
      final state = await bloc.stream.firstWhere(
        (s) => s.status == HomeStatus.loaded,
      );

      final dashboard = state.dashboard!;
      expect(dashboard.nutrition.consumedCalories, 640);
      expect(
        dashboard.nutrition.goalCalories,
        onboarding.effectiveTargets.calories,
      );
      expect(dashboard.nutrition.protein.consumed, 52);
      expect(dashboard.water.consumedMl, 500);
      expect(dashboard.recentMeal?.title, 'Grilled chicken rice bowl');
      // Fish allergy excludes salmon suggestions.
      expect(
        dashboard.suggestion?.title.toLowerCase() ?? '',
        isNot(contains('salmon')),
      );
    },
  );
}
