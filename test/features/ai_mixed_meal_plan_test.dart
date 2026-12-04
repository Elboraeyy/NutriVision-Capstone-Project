import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision_capstone_project/core/theme/app_theme.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/presentation/widgets/meal_plan_widgets.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/data/datasources/plan_recipes_remote_data_source.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/data/repositories/in_memory_meal_plan_repository.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/entities/daily_meal_plan.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/entities/planned_meal.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/presentation/widgets/planned_ai_recipe.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/presentation/widgets/planned_meal_preview.dart';
import 'package:nutrivision_capstone_project/features/onboarding/data/repositories/in_memory_onboarding_repository.dart';
import 'package:nutrivision_capstone_project/features/onboarding/domain/entities/nutrition_targets.dart';
import 'package:nutrivision_capstone_project/features/onboarding/domain/entities/onboarding_profile.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/repositories/in_memory_recommendations_repository.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/entities/recipe.dart';

// Owner request, 2026-12-04: the catalog is small, so generated plans mix
// catalog meals with recipes the AI writes. Plan:
// agents/tests/features/ai_plan_generate.md.

Recipe _catalog(String id, String slot, int calories) => Recipe(
  id: id,
  title: 'Catalog $id',
  description: '',
  totalTime: '',
  difficulty: '',
  proteinPerServing: '30 g protein',
  calories: calories,
  protein: '30 g',
  carbs: '${((calories - 30 * 4 - 15 * 9) / 4).round()} g',
  fat: '15 g',
  imageUrl: '',
  ingredients: const [],
  steps: const [],
  prepTime: '',
  cookTime: '',
  mealTypes: {slot},
);

Map<String, Object?> _aiJson(
  String title,
  String mealType,
  int calories, {
  List<String> ingredients = const ['chickpeas', 'spinach'],
}) => {
  'title': title,
  'description': 'Simple and filling.',
  'servings': 1,
  'calories': calories,
  'proteinG': 30,
  'carbsG': ((calories - 30 * 4 - 15 * 9) / 4).round(),
  'fatG': 15,
  'mealTypes': [mealType],
  'ingredients': [
    for (final name in ingredients) {'name': name, 'quantity': '1 cup'},
  ],
  'steps': ['Cook it.', 'Serve it warm.'],
};

class _FakePlanRecipes implements PlanRecipesRemoteDataSource {
  _FakePlanRecipes(this.reply, {this.fail = false});

  final List<Map<String, Object?>> reply;
  final bool fail;
  final requests = <PlanRecipesRequest>[];

  @override
  Future<List<Recipe>> recipesFor(PlanRecipesRequest request) async {
    requests.add(request);
    if (fail) throw StateError('offline');
    return PlanRecipeParser.parseAll(reply);
  }
}

void main() {
  late InMemoryOnboardingRepository onboarding;

  setUp(() async {
    onboarding = InMemoryOnboardingRepository();
    await onboarding.saveDraft(
      const OnboardingProfile(
        allergies: {'Eggs'},
        customTargets: NutritionTargets(
          calories: 2000,
          proteinGrams: 120,
          carbsGrams: 220,
          fatGrams: 70,
          waterMl: 2500,
        ),
      ),
    );
  });

  InMemoryMealPlanRepository repository(PlanRecipesRemoteDataSource? ai) {
    final plans = InMemoryMealPlanRepository(
      onboardingRepository: onboarding,
      recommendationsRepository: InMemoryRecommendationsRepository(
        initialRecipes: [
          _catalog('b', 'Breakfast', 500),
          _catalog('l', 'Lunch', 700),
          _catalog('d', 'Dinner', 600),
          _catalog('s', 'Snack', 200),
        ],
      ),
      planRecipes: ai,
    );
    addTearDown(plans.dispose);
    return plans;
  }

  Future<List<DailyMealPlan>> generate(
    InMemoryMealPlanRepository plans, {
    int days = 2,
    bool includeAiRecipes = true,
  }) => plans.generateAiPlan(
    goal: 'Maintain',
    startDate: DateTime(2026, 12, 5),
    durationDays: days,
    availableFoods: const [],
    mealPattern: '3 meals + 1 snack',
    includeAiRecipes: includeAiRecipes,
  );

  final aiReply = [
    _aiJson('Herby chickpea lunch bowl', 'Lunch', 690),
    _aiJson('Tomato bean dinner stew', 'Dinner', 620),
    _aiJson('Lentil lunch wrap', 'Lunch', 710),
    _aiJson('Spiced lentil dinner', 'Dinner', 590),
  ];

  test('a plan mixes catalog meals with AI-written ones', () async {
    final ai = _FakePlanRecipes(aiReply);
    final days = await generate(repository(ai));

    final meals = [for (final d in days) ...d.meals];
    expect(meals.where((m) => m.isAiGenerated), isNotEmpty);
    expect(meals.where((m) => !m.isAiGenerated), isNotEmpty);
    for (final day in days) {
      expect(day.statusNote, startsWith('Catalog + AI'));
    }
    // Each AI recipe is used once, keeps its steps, and is marked.
    final aiMeals = meals.where((m) => m.isAiGenerated).toList();
    expect(aiMeals.map((m) => m.title).toSet(), hasLength(aiMeals.length));
    expect(aiMeals.first.aiRecipe!.steps, hasLength(2));
    expect(aiMeals.first.recipeId, startsWith('ai-generated:plan:'));

    // Only what the AI needs is sent: slots, diet, allergies, liked foods,
    // and catalog titles to avoid.
    final request = ai.requests.single;
    expect(request.allergies, ['Eggs']);
    expect(request.avoidTitles, contains('Catalog l'));
    expect(request.slots, isNotEmpty);
    expect(request.toJson()['mode'], 'plan');
  });

  // Owner report, 2026-12-04: plans still came out catalog-only. An AI
  // recipe far from the slot's calories was dropped; it is now portioned.
  test(
    'a smaller or larger AI recipe is portioned to fit, not dropped',
    () async {
      final days = await generate(
        repository(
          _FakePlanRecipes([_aiJson('Small lunch bowl', 'Lunch', 350)]),
        ),
        days: 1,
      );

      final aiMeal = days.single.meals.singleWhere((m) => m.isAiGenerated);
      expect(aiMeal.title, 'Small lunch bowl');
      expect(aiMeal.servings, 2);
      expect(aiMeal.calories, 700);
    },
  );

  // Owner request, 2026-12-04: "Generate new meal" offers AI meals too,
  // fitting the user's goal, alternating with catalog ones.
  test(
    'Generate new meal alternates AI and catalog meals for the slot',
    () async {
      final ai = _FakePlanRecipes([
        _aiJson('Herby chickpea lunch bowl', 'Lunch', 350),
      ]);
      final plans = repository(ai);

      final first = await plans.cycleAlternativeMeal(
        'm2_cat_l@2026-12-05#1',
        includeAiRecipes: true,
      );
      expect(first.isAiGenerated, isTrue);
      expect(first.type, 'Lunch');
      expect(first.id, 'm2_cat_l@2026-12-05#1');
      // Portioned toward the lunch share of 2,000 kcal (35%: 700 kcal).
      expect(first.servings, 2);
      final request = ai.requests.single;
      expect(request.slots.single.mealType, 'Lunch');
      expect(request.slots.single.calories, 700);
      expect(request.avoidTitles, contains('Catalog l'));

      final second = await plans.cycleAlternativeMeal(
        'm2_cat_l@2026-12-05#1',
        includeAiRecipes: true,
      );
      expect(second.isAiGenerated, isFalse);

      // Without permission it never asks the AI.
      final third = await plans.cycleAlternativeMeal('m2_cat_l@2026-12-05#1');
      expect(third.isAiGenerated, isFalse);
      expect(ai.requests, hasLength(1));
    },
  );

  // Owner report, 2026-12-04: Taameya → (Generate) AI meal → (Generate)
  // Taameya again. Generate new meal must never go back to a meal it showed.
  test('Generate new meal never returns to a meal already shown', () async {
    final ai = _FakePlanRecipes([
      _aiJson('Shakshuka breakfast plate', 'Breakfast', 500),
      _aiJson('Oat breakfast bowl', 'Breakfast', 480),
    ]);
    final plans = InMemoryMealPlanRepository(
      onboardingRepository: onboarding,
      recommendationsRepository: InMemoryRecommendationsRepository(
        initialRecipes: [
          _catalog('taameya', 'Breakfast', 500),
          _catalog('foul', 'Breakfast', 480),
          _catalog('cheese', 'Breakfast', 520),
          _catalog('l', 'Lunch', 700),
          _catalog('d', 'Dinner', 600),
          _catalog('s', 'Snack', 200),
        ],
      ),
      planRecipes: ai,
    );
    addTearDown(plans.dispose);
    final day = (await generate(
      plans,
      days: 1,
      includeAiRecipes: false,
    )).single;
    final breakfast = day.meals.firstWhere((m) => m.type == 'Breakfast');

    final shown = <String>[breakfast.title];
    for (var press = 0; press < 4; press++) {
      final next = await plans.cycleAlternativeMeal(
        breakfast.id,
        includeAiRecipes: true,
      );
      expect(shown, isNot(contains(next.title)), reason: 'press $press');
      shown.add(next.title);
    }
  });

  test('an AI recipe with the user allergen is never planned', () async {
    final ai = _FakePlanRecipes([
      _aiJson(
        'Egg fried lunch rice',
        'Lunch',
        700,
        ingredients: ['eggs', 'rice'],
      ),
      _aiJson('Omelette dinner', 'Dinner', 600, ingredients: ['egg', 'cheese']),
    ]);
    final days = await generate(repository(ai));

    final meals = [for (final d in days) ...d.meals];
    expect(meals.where((m) => m.isAiGenerated), isEmpty);
    expect(meals.map((m) => m.title), isNot(contains('Egg fried lunch rice')));
  });

  test('without permission or with the AI offline the plan is the '
      "catalog's", () async {
    final ai = _FakePlanRecipes(aiReply);
    final notAllowed = await generate(repository(ai), includeAiRecipes: false);
    expect(ai.requests, isEmpty);
    expect(
      [for (final d in notAllowed) ...d.meals].any((m) => m.isAiGenerated),
      isFalse,
    );
    expect(notAllowed.first.statusNote, startsWith('Catalog 2-day'));

    final offline = await generate(
      repository(_FakePlanRecipes(aiReply, fail: true)),
    );
    expect(offline, hasLength(2));
    expect(
      [for (final d in offline) ...d.meals].any((m) => m.isAiGenerated),
      isFalse,
    );
  });

  test('an AI meal keeps its recipe through storage', () async {
    final days = await generate(repository(_FakePlanRecipes(aiReply)));
    final meal = [
      for (final d in days) ...d.meals,
    ].firstWhere((m) => m.isAiGenerated);

    final again = PlannedMeal.fromJson(meal.toJson());
    expect(again.isAiGenerated, isTrue);
    expect(again.aiRecipe!.ingredients.first.name, 'chickpeas');
    expect(again.aiRecipe!.steps, meal.aiRecipe!.steps);

    // It opens as an AI recipe and is logged without a catalog link.
    final recipe = plannedAiRecipe(meal)!;
    expect(recipe.steps, hasLength(2));
    expect(recipe.tagline, contains('AI-generated'));
    final day = days.firstWhere((d) => d.meals.contains(meal));
    expect(plannedMealAsLoggedMeal(day, meal, eaten: true).recipeId, isNull);
  });

  test('the device rejects incomplete or implausible AI recipes', () {
    final noSteps = {
      ..._aiJson('No steps', 'Lunch', 700),
      'steps': ['One'],
    };
    final wrongCalories = {
      ..._aiJson('Wrong calories', 'Lunch', 700),
      'calories': 2500,
    };
    final good = _aiJson('Good bowl', 'Lunch', 700);

    final parsed = PlanRecipeParser.parseAll([noSteps, wrongCalories, good]);
    expect(parsed.map((r) => r.title), ['Good bowl']);
    expect(parsed.single.isNutritionEstimate, isTrue);
  });

  testWidgets('an AI meal card says the AI wrote it', (tester) async {
    final days = await generate(repository(_FakePlanRecipes(aiReply)));
    final meals = [for (final d in days) ...d.meals];
    final aiMeal = meals.firstWhere((m) => m.isAiGenerated);
    final catalogMeal = meals.firstWhere((m) => !m.isAiGenerated);
    final handle = tester.ensureSemantics();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: ListView(
            children: [
              PlannedMealCard(meal: aiMeal),
              PlannedMealCard(meal: catalogMeal),
            ],
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('AI recipe'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('Recipe written by AI')),
      findsOneWidget,
    );
    handle.dispose();
  });
}
