import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/data/repositories/in_memory_meal_plan_repository.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/data/services/catalog_plan_builder.dart';
import 'package:nutrivision_capstone_project/features/onboarding/data/repositories/in_memory_onboarding_repository.dart';
import 'package:nutrivision_capstone_project/features/onboarding/domain/entities/onboarding_profile.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/repositories/in_memory_recommendations_repository.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/entities/recipe.dart';

/// Draft plans use real catalog recipes that approach the user's targets,
/// never repeat a recipe, respect allergies, and say honestly where they
/// came from.
void main() {
  Recipe recipe(
    String id,
    String slot, {
    int calories = 500,
    int protein = 30,
    Set<String> allergens = const {},
  }) => Recipe(
    id: id,
    title: 'Recipe $id',
    description: '',
    totalTime: '',
    difficulty: '',
    proteinPerServing: '$protein g protein',
    calories: calories,
    protein: '$protein g',
    carbs: '40 g',
    fat: '10 g',
    imageUrl: '',
    ingredients: const [],
    steps: const [],
    prepTime: '',
    cookTime: '',
    mealTypes: {slot},
    allergens: allergens,
  );

  group('CatalogPlanBuilder.pick', () {
    const slots = ['Breakfast', 'Lunch', 'Dinner', 'Snack'];

    test('chooses the recipe closest to the slot share of the calories', () {
      final picked = CatalogPlanBuilder.pick(
        [
          recipe('tiny', 'Lunch', calories: 150),
          recipe('right', 'Lunch', calories: 700),
          recipe('huge', 'Lunch', calories: 1500),
        ],
        slot: 'Lunch',
        slots: slots,
        targetCalories: 2000, // lunch share 35% = 700
        targetProtein: 100,
      );

      expect(picked?.id, 'right');
    });

    test('only recipes for the slot are considered', () {
      final picked = CatalogPlanBuilder.pick(
        [recipe('dinner-only', 'Dinner')],
        slot: 'Breakfast',
        slots: slots,
        targetCalories: 2000,
        targetProtein: 100,
      );

      expect(picked, isNull);
    });

    test('a recipe already in the plan is skipped while others exist', () {
      final picked = CatalogPlanBuilder.pick(
        [
          recipe('best', 'Dinner', calories: 600),
          recipe('other', 'Dinner', calories: 450),
        ],
        slot: 'Dinner',
        slots: slots,
        targetCalories: 2000,
        targetProtein: 100,
        usedIds: {'best'},
      );

      expect(picked?.id, 'other');
    });

    test('a recipe is reused only when it is the only one for the slot', () {
      final picked = CatalogPlanBuilder.pick(
        [recipe('only', 'Dinner')],
        slot: 'Dinner',
        slots: slots,
        targetCalories: 2000,
        targetProtein: 100,
        usedIds: {'only'},
      );

      expect(picked?.id, 'only');
    });
  });

  group('generateAiPlan from the catalog', () {
    late InMemoryOnboardingRepository onboarding;

    setUp(() {
      onboarding = InMemoryOnboardingRepository();
    });

    InMemoryMealPlanRepository planWith(List<Recipe> recipes) =>
        InMemoryMealPlanRepository(
          onboardingRepository: onboarding,
          recommendationsRepository: InMemoryRecommendationsRepository(
            initialRecipes: recipes,
          ),
        );

    Future<List<Recipe>> catalogOf(int perSlot) async => [
      for (final slot in ['Breakfast', 'Lunch', 'Dinner', 'Snack'])
        for (var i = 0; i < perSlot; i++)
          recipe('$slot-$i', slot, calories: 300 + i * 100),
    ];

    test('every planned meal is a catalog recipe with a valid link', () async {
      final plans = planWith(await catalogOf(3));
      addTearDown(plans.dispose);

      final days = await plans.generateAiPlan(
        goal: 'Maintain',
        startDate: DateTime(2026, 12, 3),
        durationDays: 1,
        availableFoods: const [],
        mealPattern: '3 meals + 1 snack',
      );

      final meals = days.single.meals;
      expect(meals.map((m) => m.recipeId), everyElement(isNotNull));
      expect(meals.map((m) => m.recipeId).toSet().length, meals.length);
      expect(days.single.statusNote, startsWith('Catalog 1-day draft'));
    });

    test(
      'no recipe repeats across the days while the catalog allows',
      () async {
        final plans = planWith(await catalogOf(3));
        addTearDown(plans.dispose);

        final days = await plans.generateAiPlan(
          goal: 'Maintain',
          startDate: DateTime(2026, 12, 3),
          durationDays: 3,
          availableFoods: const [],
          mealPattern: '3 meals + 1 snack',
        );

        final ids = [
          for (final d in days)
            for (final m in d.meals) m.recipeId,
        ];
        expect(ids.toSet().length, ids.length);
      },
    );

    test('a recipe with the user allergen is never planned', () async {
      await onboarding.saveDraft(const OnboardingProfile(allergies: {'Eggs'}));
      final plans = planWith([
        recipe('eggy', 'Breakfast', allergens: {'Eggs'}),
        recipe('safe', 'Breakfast'),
        recipe('l', 'Lunch'),
        recipe('d', 'Dinner'),
        recipe('s', 'Snack'),
      ]);
      addTearDown(plans.dispose);

      final days = await plans.generateAiPlan(
        goal: 'Maintain',
        startDate: DateTime(2026, 12, 3),
        durationDays: 2,
        availableFoods: const [],
        mealPattern: '3 meals + 1 snack',
      );

      final ids = [
        for (final d in days)
          for (final m in d.meals) m.recipeId,
      ];
      expect(ids, isNot(contains('eggy')));
    });

    test('without a catalog the draft says it is built in', () async {
      final plans = InMemoryMealPlanRepository(
        onboardingRepository: onboarding,
      );
      addTearDown(plans.dispose);

      final days = await plans.generateAiPlan(
        goal: 'Maintain',
        startDate: DateTime(2026, 12, 3),
        durationDays: 1,
        availableFoods: const [],
        mealPattern: '3 meals + 1 snack',
      );

      expect(days.single.statusNote, startsWith('Built-in 1-day draft'));
    });
  });
}
