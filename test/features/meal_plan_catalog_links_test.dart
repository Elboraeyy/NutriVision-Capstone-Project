import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/data/repositories/in_memory_meal_plan_repository.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/entities/planned_meal.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/repositories/in_memory_recommendations_repository.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/entities/recipe.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/repositories/recommendations_repository.dart';

/// Generated meal plans link a meal to a recipe only when the active recipe
/// catalog (Supabase in the app) has it, so tapping a planned meal never
/// opens a recipe that does not exist.
void main() {
  const catalogRecipeId = 'catalog-lunch-bowl';

  Set<String?> linksIn(Iterable<PlannedMeal> meals) => {
    for (final meal in meals) meal.recipeId,
  };

  group('a catalog without the sample recipes', () {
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

    test('today\'s plan links no recipe missing from the catalog', () async {
      final today = await plans.getMealPlanForDate(DateTime.now());

      expect(today.meals, isNotEmpty);
      expect(linksIn(today.meals), everyElement(isNull));
    });

    test('an AI draft links no recipe missing from the catalog', () async {
      final draft = await plans.generateAiPlan(
        goal: 'Maintain',
        startDate: DateTime(2026, 12, 1),
        durationDays: 7,
        availableFoods: const [],
        mealPattern: '3 meals + 1 snack',
      );

      final links = linksIn(draft.expand((day) => day.meals));
      expect(links.whereType<String>(), everyElement(catalogRecipeId));
    });

    test('alternatives link only catalog recipes', () async {
      final today = await plans.getMealPlanForDate(DateTime.now());
      final links = <String?>{};
      for (final meal in today.meals) {
        for (var i = 0; i < 4; i++) {
          links.add((await plans.cycleAlternativeMeal(meal.id)).recipeId);
        }
      }

      expect(links.whereType<String>(), everyElement(catalogRecipeId));
    });
  });

  test('template recipes that are in the catalog stay linked', () async {
    final catalog = InMemoryRecommendationsRepository();
    final plans = InMemoryMealPlanRepository(
      recommendationsRepository: catalog,
    );
    addTearDown(() {
      plans.dispose();
      catalog.dispose();
    });

    final draft = await plans.generateAiPlan(
      goal: 'Maintain',
      startDate: DateTime(2026, 12, 1),
      durationDays: 7,
      availableFoods: const [],
      mealPattern: '3 meals + 1 snack',
    );

    expect(
      linksIn(draft.expand((day) => day.meals)),
      contains('sample-chicken-quinoa-bowl'),
    );
  });

  test('an unavailable catalog still gives a plan, without links', () async {
    final plans = InMemoryMealPlanRepository(
      recommendationsRepository: _UnavailableCatalog(),
    );
    addTearDown(plans.dispose);

    final draft = await plans.generateAiPlan(
      goal: 'Maintain',
      startDate: DateTime(2026, 12, 1),
      durationDays: 7,
      availableFoods: const [],
      mealPattern: '3 meals + 1 snack',
    );

    expect(draft, hasLength(7));
    expect(linksIn(draft.expand((day) => day.meals)), everyElement(isNull));
  });

  test('an unavailable catalog still gives alternatives', () async {
    final plans = InMemoryMealPlanRepository(
      recommendationsRepository: _UnavailableCatalog(),
    );
    addTearDown(plans.dispose);
    final today = await plans.getMealPlanForDate(DateTime.now());

    for (final meal in today.meals) {
      final alternative = await plans.cycleAlternativeMeal(meal.id);
      expect(alternative.id, meal.id);
      expect(alternative.recipeId, isNull);
    }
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
