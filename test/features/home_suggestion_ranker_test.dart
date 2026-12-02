import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision_capstone_project/features/home/data/repositories/in_memory_home_repository.dart';
import 'package:nutrivision_capstone_project/features/home/data/services/home_suggestion_ranker.dart';
import 'package:nutrivision_capstone_project/features/meals/data/repositories/in_memory_meals_repository.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/logged_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/meal_nutrition.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/repositories/in_memory_recommendations_repository.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/entities/recipe.dart';

/// Home suggestion: right for the hour, within the calories left, useful for
/// the protein missing, not recently eaten, and honest about what it does.
void main() {
  Recipe recipe(
    String id, {
    Set<String> mealTypes = const {'Dinner'},
    int calories = 500,
    int protein = 30,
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
    mealTypes: mealTypes,
  );

  List<String> ids(List<Recipe> recipes) => [for (final r in recipes) r.id];

  group('HomeSuggestionRanker', () {
    test(
      'a recipe for the current slot beats a bigger-protein one for another',
      () {
        final ranked = HomeSuggestionRanker.rank(
          [
            recipe('steak', mealTypes: {'Dinner'}, protein: 60),
            recipe('oats', mealTypes: {'Breakfast'}, protein: 20),
          ],
          slot: 'Breakfast',
          remainingCalories: 1500,
          remainingProtein: 100,
        );

        expect(ranked.first.id, 'oats');
      },
    );

    test('a recipe far over the calories left ranks below one that fits', () {
      final ranked = HomeSuggestionRanker.rank(
        [recipe('big', calories: 1200), recipe('fit', calories: 350)],
        slot: 'Dinner',
        remainingCalories: 400,
        remainingProtein: 20,
      );

      expect(ids(ranked), ['fit', 'big']);
    });

    test(
      'more of the missing protein ranks higher, but only up to what is missing',
      () {
        final ranked = HomeSuggestionRanker.rank(
          [
            recipe('low', protein: 10),
            recipe('right', protein: 40),
            recipe('huge', protein: 90),
          ],
          slot: 'Dinner',
          remainingCalories: 1000,
          remainingProtein: 40,
        );

        // "right" and "huge" both cover the 40 g missing; ties keep catalog order.
        expect(ids(ranked), ['right', 'huge', 'low']);
      },
    );

    test('a recipe eaten recently is not suggested first', () {
      final ranked = HomeSuggestionRanker.rank(
        [recipe('eaten'), recipe('new')],
        slot: 'Dinner',
        remainingCalories: 1000,
        remainingProtein: 30,
        recentRecipeIds: {'eaten'},
      );

      expect(ranked.first.id, 'new');
    });

    test('when the calories are used up, lighter ideas come first', () {
      final ranked = HomeSuggestionRanker.rank(
        [recipe('heavy', calories: 900), recipe('light', calories: 150)],
        slot: 'Dinner',
        remainingCalories: 0,
        remainingProtein: 0,
      );

      expect(ranked.first.id, 'light');
    });

    test('a recipe without meal types is neither favored nor excluded', () {
      final ranked = HomeSuggestionRanker.rank(
        [
          recipe('wrong', mealTypes: {'Breakfast'}),
          recipe('unknown', mealTypes: const {}),
        ],
        slot: 'Dinner',
        remainingCalories: 1000,
        remainingProtein: 20,
      );

      expect(ranked.first.id, 'unknown');
    });
  });

  group('the Home card text is honest', () {
    Future<String> descriptionFor({
      required List<Recipe> recipes,
      List<LoggedMeal> logged = const [],
    }) async {
      final meals = InMemoryMealsRepository(seedDefaultIfEmpty: false);
      for (final meal in logged) {
        await meals.saveMeal(meal);
      }
      final home = InMemoryHomeRepository(
        mealsRepository: meals,
        recommendationsRepository: InMemoryRecommendationsRepository(
          initialRecipes: recipes,
        ),
      );
      final dashboard = await home.getDashboard();
      return dashboard.suggestion!.description;
    }

    test('a recipe that covers the protein says so', () async {
      final text = await descriptionFor(
        recipes: [
          recipe('big', mealTypes: const {}, calories: 600, protein: 200),
        ],
      );

      expect(text, startsWith('Covers your remaining'));
    });

    test('a recipe that only helps says how much', () async {
      final text = await descriptionFor(
        recipes: [
          recipe('small', mealTypes: const {}, calories: 300, protein: 20),
        ],
      );

      expect(text, contains('Adds 20 g of your remaining'));
      expect(text, isNot(contains('Closes')));
    });

    test('a recipe over the calories left says so', () async {
      final eaten = LoggedMeal(
        id: 'm1',
        name: 'Big lunch',
        category: 'Lunch',
        timeLabel: 'Today',
        servingLabel: '1 serving',
        imageUrl: '',
        nutrition: MealNutrition.fromTotals(
          calories: 1800,
          proteinGrams: 60,
          carbsGrams: 200,
          fatGrams: 60,
        ),
        foods: const [],
        loggedAt: DateTime.now(),
      );
      final text = await descriptionFor(
        recipes: [
          recipe('heavy', mealTypes: const {}, calories: 900, protein: 30),
        ],
        logged: [eaten],
      );

      expect(text, contains('more than the'));
    });
  });
}
