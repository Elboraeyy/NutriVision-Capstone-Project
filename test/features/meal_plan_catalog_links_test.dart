import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/data/repositories/in_memory_meal_plan_repository.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/entities/planned_meal.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/repositories/in_memory_recommendations_repository.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/entities/recipe.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/repositories/recommendations_repository.dart';
import 'fakes/meal_plan_fixtures.dart';

/// Every meal in a plan is a recipe of the active catalog (Supabase in the
/// app): nothing is invented, so tapping a planned meal always opens a recipe
/// that exists. Without a catalog there is nothing to plan.
void main() {
  const catalogRecipeId = 'catalog-lunch-bowl';

  Set<String?> linksIn(Iterable<PlannedMeal> meals) => {
    for (final meal in meals) meal.recipeId,
  };

  group('a catalog with a single lunch recipe', () {
    late InMemoryRecommendationsRepository catalog;
    late InMemoryMealPlanRepository plans;

    setUp(() {
      catalog = InMemoryRecommendationsRepository(
        initialRecipes: [
          _recipe(catalogRecipeId, mealTypes: {'Lunch'}),
        ],
      );
      plans = InMemoryMealPlanRepository(recommendationsRepository: catalog);
    });

    tearDown(() {
      plans.dispose();
      catalog.dispose();
    });

    test(
      'the plan of a day holds only that recipe, no made-up meals',
      () async {
        final today = await approveCatalogDay(plans, DateTime.now());

        expect(today.meals, hasLength(1));
        expect(linksIn(today.meals), {catalogRecipeId});
      },
    );

    test('an AI draft holds only catalog recipes', () async {
      final draft = await plans.generateAiPlan(
        goal: 'Maintain',
        startDate: DateTime(2026, 12, 1),
        durationDays: 7,
        availableFoods: const [],
        mealPattern: '3 meals + 1 snack',
      );

      expect(linksIn(draft.expand((day) => day.meals)), {catalogRecipeId});
    });

    test('alternatives are catalog recipes, and none exists for a slot '
        'without recipes', () async {
      final today = await approveCatalogDay(plans, DateTime.now());
      final alternative = await plans.cycleAlternativeMeal(
        today.meals.single.id,
      );

      expect(alternative.recipeId, catalogRecipeId);
      expect(
        () => plans.cycleAlternativeMeal('m1_cat_x@2026-12-01#0'),
        throwsStateError,
      );
    });
  });

  test('the sample catalog fills every slot of the day', () async {
    final catalog = InMemoryRecommendationsRepository();
    final plans = InMemoryMealPlanRepository(
      recommendationsRepository: catalog,
    );
    addTearDown(() {
      plans.dispose();
      catalog.dispose();
    });

    final today = await approveCatalogDay(plans, DateTime.now());

    expect(today.meals.map((m) => m.type), [
      'Breakfast',
      'Lunch',
      'Dinner',
      'Snack',
    ]);
    expect(
      linksIn(today.meals).every((id) => id!.startsWith('sample-')),
      isTrue,
    );
  });

  test('an unavailable catalog gives an empty day and no draft', () async {
    final plans = InMemoryMealPlanRepository(
      recommendationsRepository: _UnavailableCatalog(),
    );
    addTearDown(plans.dispose);

    final today = await plans.getMealPlanForDate(DateTime.now());
    expect(today.meals, isEmpty);
    expect(
      () => plans.generateAiPlan(
        goal: 'Maintain',
        startDate: DateTime(2026, 12, 1),
        durationDays: 3,
        availableFoods: const [],
        mealPattern: '3 meals + 1 snack',
      ),
      throwsStateError,
    );
  });

  test('without any catalog the day is empty too', () async {
    final plans = InMemoryMealPlanRepository();
    addTearDown(plans.dispose);

    final today = await plans.getMealPlanForDate(DateTime.now());

    expect(today.meals, isEmpty);
  });
}

Recipe _recipe(String id, {Set<String> mealTypes = const {'Lunch'}}) => Recipe(
  id: id,
  title: 'Catalog bowl',
  description: 'A bowl from the catalog.',
  totalTime: '20 min',
  difficulty: 'Easy',
  proteinPerServing: '30 g',
  calories: 500,
  protein: '30 g',
  carbs: '50 g',
  fat: '15 g',
  imageUrl: '',
  ingredients: const [],
  steps: const [],
  prepTime: '10 min',
  cookTime: '10 min',
  mealTypes: mealTypes,
);

/// A catalog that cannot be reached (for example Supabase while offline).
class _UnavailableCatalog implements RecommendationsRepository {
  Never _fail() => throw StateError('catalog unavailable');

  @override
  Stream<void> get changes => const Stream<void>.empty();

  @override
  Future<void> initialize() async => _fail();

  @override
  Future<List<Recipe>> getRecommendedRecipes() async => _fail();

  @override
  Future<Recipe?> getRecipeById(String id) async => _fail();

  @override
  Future<List<Recipe>> searchRecipes({
    String? query,
    List<String>? ingredients,
    int? maxCalories,
    int? minProtein,
  }) async => _fail();

  @override
  Future<void> toggleSaveRecipe(String id) async => _fail();

  @override
  Future<List<Recipe>> getSavedRecipes() async => _fail();
}
