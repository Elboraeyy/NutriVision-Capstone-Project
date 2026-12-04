import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/data/repositories/in_memory_meal_plan_repository.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/data/services/catalog_plan_builder.dart';
import 'package:nutrivision_capstone_project/features/onboarding/data/repositories/in_memory_onboarding_repository.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/entities/planned_meal.dart';
import 'package:nutrivision_capstone_project/features/onboarding/domain/entities/nutrition_targets.dart';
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
    int carbs = 40,
    int fat = 10,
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
    carbs: '$carbs g',
    fat: '$fat g',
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

    test('a day never repeats a recipe while another one fits', () {
      // Every snack was used on earlier days; the two snacks of this day
      // still differ.
      final day = CatalogPlanBuilder.pickDay(
        [
          recipe('s1', 'Snack', calories: 200),
          recipe('s2', 'Snack', calories: 260),
        ],
        slots: const ['Snack', 'Snack'],
        targetCalories: 400,
        targetProtein: 30,
        usedIds: {'s1', 's2'},
      );

      expect(day.map((p) => p?.recipe.id).toSet(), {'s1', 's2'});
    });
  });

  // Audit improvement, 2026-12-03: recipes are fixed portions, so a day of
  // small recipes stayed far under the target. Portions of 0.5 to 2
  // servings let the day reach it.
  group('portions', () {
    late InMemoryOnboardingRepository onboarding;

    setUp(() => onboarding = InMemoryOnboardingRepository());

    test('a small catalog still reaches the calorie target', () async {
      await onboarding.saveDraft(
        const OnboardingProfile(
          customTargets: NutritionTargets(
            calories: 2100,
            proteinGrams: 130,
            carbsGrams: 240,
            fatGrams: 70,
            waterMl: 2500,
          ),
        ),
      );
      final plans = InMemoryMealPlanRepository(
        onboardingRepository: onboarding,
        recommendationsRepository: InMemoryRecommendationsRepository(
          initialRecipes: [
            recipe(
              'b',
              'Breakfast',
              calories: 400,
              protein: 25,
              carbs: 50,
              fat: 12,
            ),
            recipe(
              'l',
              'Lunch',
              calories: 450,
              protein: 35,
              carbs: 45,
              fat: 14,
            ),
            recipe(
              'd',
              'Dinner',
              calories: 420,
              protein: 30,
              carbs: 45,
              fat: 13,
            ),
            recipe('s', 'Snack', calories: 200, protein: 10, carbs: 25, fat: 6),
          ],
        ),
      );
      addTearDown(plans.dispose);

      final days = await plans.generateAiPlan(
        goal: 'Maintain',
        startDate: DateTime(2026, 12, 3),
        durationDays: 1,
        availableFoods: const [],
        mealPattern: '3 meals + 1 snack',
      );

      final meals = days.single.meals;
      final calories = meals.fold<int>(0, (sum, m) => sum + m.calories);
      // One serving of each is only 1,470 kcal.
      expect(
        (calories - 2100).abs(),
        lessThanOrEqualTo(105),
        reason: '$calories kcal',
      );
      expect(meals.any((m) => m.servings != 1), isTrue);
      final lunch = meals.firstWhere((m) => m.type == 'Lunch');
      expect(lunch.calories, (450 * lunch.servings).round());
      expect(lunch.proteinGrams, (35 * lunch.servings).round());
    });

    test('one serving stays when it already fits', () async {
      final day = CatalogPlanBuilder.pickDay(
        [recipe('l', 'Lunch', calories: 700, protein: 50, carbs: 70, fat: 20)],
        slots: const ['Lunch'],
        targetCalories: 700,
        targetProtein: 50,
        targetCarbs: 70,
        targetFat: 20,
      );

      expect(day.single?.servings, 1);
    });

    test('servings survive saving and default to one', () {
      final meal = CatalogPlanBuilder.plannedMeal(
        recipe('l', 'Lunch', calories: 450, protein: 35),
        slot: 'Lunch',
        servings: 1.5,
      );
      expect(meal.calories, 675);
      expect(meal.servingsLabel, '1.5 servings');

      final restored = PlannedMeal.fromJson(meal.toJson());
      expect(restored.servings, 1.5);
      final legacy = meal.toJson()..remove('servings');
      expect(PlannedMeal.fromJson(legacy).servings, 1);
      expect(
        CatalogPlanBuilder.plannedMeal(
          recipe('h', 'Snack', calories: 200),
          slot: 'Snack',
          servings: .5,
        ).servingsLabel,
        '½ serving',
      );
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

    test(
      'the day as a whole approaches every target (owner, 2026-12-03)',
      () async {
        // Taking the closest recipe for each meal on its own gives 1,930 kcal
        // with 280 g carbs (target 200) and 35 g fat (target 67); a better
        // combination of the same recipes exists.
        await onboarding.saveDraft(
          const OnboardingProfile(
            customTargets: NutritionTargets(
              calories: 2000,
              proteinGrams: 150,
              carbsGrams: 200,
              fatGrams: 67,
              waterMl: 2500,
            ),
          ),
        );
        final plans = planWith([
          recipe(
            'b1',
            'Breakfast',
            calories: 480,
            protein: 40,
            carbs: 70,
            fat: 10,
          ),
          recipe(
            'b2',
            'Breakfast',
            calories: 540,
            protein: 40,
            carbs: 45,
            fat: 20,
          ),
          recipe('l1', 'Lunch', calories: 680, protein: 55, carbs: 95, fat: 12),
          recipe('l2', 'Lunch', calories: 760, protein: 55, carbs: 60, fat: 30),
          recipe(
            'd1',
            'Dinner',
            calories: 580,
            protein: 45,
            carbs: 85,
            fat: 10,
          ),
          recipe(
            'd2',
            'Dinner',
            calories: 640,
            protein: 45,
            carbs: 50,
            fat: 25,
          ),
          recipe('s1', 'Snack', calories: 190, protein: 15, carbs: 30, fat: 3),
          recipe('s2', 'Snack', calories: 230, protein: 15, carbs: 15, fat: 10),
        ]);
        addTearDown(plans.dispose);

        final days = await plans.generateAiPlan(
          goal: 'Maintain',
          startDate: DateTime(2026, 12, 3),
          durationDays: 1,
          availableFoods: const [],
          mealPattern: '3 meals + 1 snack',
        );

        final meals = days.single.meals;
        int total(int Function(PlannedMeal m) of) =>
            meals.map(of).reduce((a, b) => a + b);
        final calories = total((m) => m.calories);
        final protein = total((m) => m.proteinGrams);
        final carbs = total((m) => m.carbsGrams);
        final fat = total((m) => m.fatGrams);
        expect(meals, hasLength(4));
        expect(
          (calories - 2000).abs(),
          lessThanOrEqualTo(100),
          reason: '$calories kcal',
        );
        expect(
          (protein - 150).abs(),
          lessThanOrEqualTo(23),
          reason: '$protein g protein',
        );
        expect(
          (carbs - 200).abs(),
          lessThanOrEqualTo(30),
          reason: '$carbs g carbs',
        );
        expect((fat - 67).abs(), lessThanOrEqualTo(10), reason: '$fat g fat');
      },
    );

    test('without a catalog no draft is made up', () async {
      final plans = InMemoryMealPlanRepository(
        onboardingRepository: onboarding,
      );
      addTearDown(plans.dispose);

      expect(
        () => plans.generateAiPlan(
          goal: 'Maintain',
          startDate: DateTime(2026, 12, 3),
          durationDays: 1,
          availableFoods: const [],
          mealPattern: '3 meals + 1 snack',
        ),
        throwsStateError,
      );
    });
  });

  // Owner report, 2026-12-03: a 2,720 kcal / 218 g protein day came out at
  // 1,800 kcal and 84 g protein, because two servings of three small meals
  // were the most the planner could give.
  group('large targets', () {
    test('portions up to three servings reach a large calorie target', () {
      final recipes = [
        recipe('b', 'Breakfast', calories: 300, protein: 22, carbs: 40, fat: 8),
        recipe('l', 'Lunch', calories: 320, protein: 26, carbs: 38, fat: 9),
        recipe('d', 'Dinner', calories: 310, protein: 25, carbs: 36, fat: 9),
      ];
      final day = CatalogPlanBuilder.planDay(
        recipes,
        slots: const ['Breakfast', 'Lunch', 'Dinner'],
        targetCalories: 2720,
        targetProtein: 218,
        targetCarbs: 291,
        targetFat: 76,
      );

      final picks = day.picks.whereType<CatalogPick>();
      final calories = picks.fold<double>(
        0,
        (sum, p) => sum + p.recipe.calories * p.servings,
      );
      final protein = picks.fold<double>(
        0,
        (sum, p) => sum + p.recipe.proteinGrams * p.servings,
      );
      expect(calories, greaterThan(2720 * .92), reason: '$calories kcal');
      expect(protein, greaterThan(200), reason: '$protein g protein');
    });

    test('extra snacks fill a day the meals cannot', () {
      final recipes = [
        recipe('b', 'Breakfast', calories: 350, protein: 25, carbs: 45, fat: 9),
        recipe('l', 'Lunch', calories: 350, protein: 28, carbs: 40, fat: 10),
        recipe('d', 'Dinner', calories: 350, protein: 27, carbs: 40, fat: 10),
        recipe('s1', 'Snack', calories: 200, protein: 15, carbs: 20, fat: 6),
        recipe('s2', 'Snack', calories: 220, protein: 16, carbs: 22, fat: 7),
        recipe('s3', 'Snack', calories: 210, protein: 15, carbs: 21, fat: 6),
      ];
      final day = CatalogPlanBuilder.planDay(
        recipes,
        slots: const ['Breakfast', 'Lunch', 'Dinner', 'Snack'],
        targetCalories: 5000,
        targetProtein: 380,
        targetCarbs: 520,
        targetFat: 140,
      );

      expect(day.slots.length, greaterThan(4));
      final calories = day.picks.whereType<CatalogPick>().fold<double>(
        0,
        (sum, p) => sum + p.recipe.calories * p.servings,
      );
      expect(calories, greaterThan(5000 * .9), reason: '$calories kcal');
    });

    test('no extra snack when the meals already fit', () {
      final day = CatalogPlanBuilder.planDay(
        [
          recipe(
            'b',
            'Breakfast',
            calories: 500,
            protein: 35,
            carbs: 55,
            fat: 15,
          ),
          recipe('l', 'Lunch', calories: 700, protein: 50, carbs: 75, fat: 22),
          recipe('d', 'Dinner', calories: 600, protein: 45, carbs: 65, fat: 18),
          recipe('s', 'Snack', calories: 200, protein: 15, carbs: 20, fat: 6),
        ],
        slots: const ['Breakfast', 'Lunch', 'Dinner', 'Snack'],
        targetCalories: 2000,
        targetProtein: 145,
        targetCarbs: 215,
        targetFat: 61,
      );

      expect(day.slots, hasLength(4));
    });
  });
}
