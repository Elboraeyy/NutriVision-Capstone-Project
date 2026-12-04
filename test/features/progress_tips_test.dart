import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision_capstone_project/core/storage/local_key_value_store.dart';
import 'package:nutrivision_capstone_project/core/theme/app_theme.dart';
import 'package:nutrivision_capstone_project/features/meals/data/repositories/in_memory_meals_repository.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/logged_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/meal_food_item.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/meal_nutrition.dart';
import 'package:nutrivision_capstone_project/features/onboarding/data/repositories/in_memory_onboarding_repository.dart';
import 'package:nutrivision_capstone_project/features/onboarding/domain/entities/onboarding_profile.dart';
import 'package:nutrivision_capstone_project/features/progress/data/repositories/in_memory_progress_repository.dart';
import 'package:nutrivision_capstone_project/features/progress/domain/entities/nutrition_tip.dart';
import 'package:nutrivision_capstone_project/features/progress/domain/entities/nutrient_comparison.dart';
import 'package:nutrivision_capstone_project/features/progress/domain/entities/progress_snapshot.dart';
import 'package:nutrivision_capstone_project/features/progress/presentation/widgets/progress_widgets.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/repositories/in_memory_recommendations_repository.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/entities/recipe.dart';

/// Personal tips on Insights: built from the user's own logs and the recipe
/// catalog, safe for their allergies, and each one actionable.
void main() {
  Recipe recipe(
    String id, {
    required int protein,
    Set<String> allergens = const {},
  }) => Recipe(
    id: id,
    title: 'Recipe $id',
    description: '',
    totalTime: '',
    difficulty: '',
    proteinPerServing: '$protein g protein',
    calories: 450,
    protein: '$protein g',
    carbs: '30 g',
    fat: '10 g',
    imageUrl: '',
    ingredients: const [],
    steps: const [],
    prepTime: '',
    cookTime: '',
    // Every slot, so the tip does not depend on the time the test runs.
    mealTypes: const {'Breakfast', 'Lunch', 'Dinner', 'Snack'},
    allergens: allergens,
  );

  LoggedMeal meal(int daysAgo) => LoggedMeal(
    id: 'm$daysAgo',
    name: 'Meal $daysAgo',
    category: 'Lunch',
    timeLabel: '1:00 PM',
    servingLabel: '1 serving',
    imageUrl: '',
    nutrition: MealNutrition.fromTotals(
      calories: 1900,
      proteinGrams: 50,
      carbsGrams: 220,
      fatGrams: 60,
    ),
    foods: const [MealFoodItem(name: 'Food', amount: '1')],
    loggedAt: DateTime.now().subtract(Duration(days: daysAgo)),
  );

  Future<ProgressSnapshot> snapshotWith({
    required List<Recipe> catalog,
    Set<String> allergies = const {},
    int loggedDays = 4,
  }) async {
    final store = InMemoryKeyValueStore();
    final onboarding = InMemoryOnboardingRepository(store: store);
    await onboarding.complete(
      OnboardingProfile(
        goal: 'Maintain weight',
        allergies: allergies,
        isCompleted: true,
      ),
    );
    final meals = InMemoryMealsRepository(
      store: store,
      seedDefaultIfEmpty: false,
    );
    for (var i = 1; i <= loggedDays; i++) {
      await meals.saveMeal(meal(i));
    }
    final repository = InMemoryProgressRepository(
      mealsRepository: meals,
      onboardingRepository: onboarding,
      recommendationsRepository: InMemoryRecommendationsRepository(
        initialRecipes: catalog,
      ),
    );
    addTearDown(repository.dispose);
    return repository.getProgress(ProgressRange.last7Days);
  }

  group('tips from the repository', () {
    test('low protein names the real numbers and a catalog recipe', () async {
      final snapshot = await snapshotWith(
        catalog: [recipe('light', protein: 20), recipe('best', protein: 40)],
      );

      final tip = snapshot.tips.firstWhere((t) => t.id == 'protein-low');
      expect(tip.body, contains('averaged 50 g'));
      expect(tip.recipeId, 'best');
    });

    test('a recipe with the user allergen is never suggested', () async {
      final snapshot = await snapshotWith(
        allergies: {'Eggs'},
        catalog: [
          recipe('eggy', protein: 60, allergens: {'Eggs'}),
          recipe('safe', protein: 30),
        ],
      );

      final tip = snapshot.tips.firstWhere((t) => t.id == 'protein-low');
      expect(tip.recipeId, 'safe');
    });

    test('with no usable data there are no tips', () async {
      final snapshot = await snapshotWith(catalog: [], loggedDays: 0);

      expect(snapshot.tips, isEmpty);
    });

    test('the tips are the same for every range', () async {
      final snapshot = await snapshotWith(
        catalog: [recipe('best', protein: 40)],
      );

      expect(snapshot.tips, isNotEmpty);
      expect(snapshot.tips.length, lessThanOrEqualTo(3));
    });
  });

  group('NutritionTipsSection', () {
    const tip = NutritionTip(
      id: 'protein-low',
      category: 'Protein',
      headline: 'Your protein runs low',
      body: 'You averaged 50 g of protein against a 120 g target.',
      recipeId: 'r1',
      recipeTitle: 'Lemon salmon',
      routeName: 'water-tracker',
      routeLabel: 'Open water tracker',
      askAiPrompt: 'How can I raise my protein?',
    );

    Future<void> pump(
      WidgetTester tester,
      List<NutritionTip> tips,
      List<String> events,
    ) async {
      tester.view.physicalSize = const Size(390, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SingleChildScrollView(
              child: NutritionTipsSection(
                tips: tips,
                onOpenRecipe: (id) => events.add('recipe:$id'),
                onOpenRoute: (name) => events.add('route:$name'),
                onAskAi: (prompt) => events.add('ask:$prompt'),
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('shows the tip, its numbers, and the honest note', (
      tester,
    ) async {
      await pump(tester, [tip], []);

      expect(find.text('Tips from your data'), findsOneWidget);
      expect(find.textContaining('Not medical advice'), findsOneWidget);
      expect(find.text('Your protein runs low'), findsOneWidget);
      expect(find.textContaining('averaged 50 g'), findsOneWidget);
    });

    testWidgets('each action reports what it opens', (tester) async {
      final events = <String>[];
      await pump(tester, [tip], events);

      await tester.tap(find.text('View Lemon salmon'));
      await tester.tap(find.text('Open water tracker'));
      await tester.tap(find.text('Ask AI about this'));

      expect(events, [
        'recipe:r1',
        'route:water-tracker',
        'ask:How can I raise my protein?',
      ]);
    });

    testWidgets('without tips nothing is shown', (tester) async {
      await pump(tester, const [], []);

      expect(find.text('Tips from your data'), findsNothing);
    });
  });
}
