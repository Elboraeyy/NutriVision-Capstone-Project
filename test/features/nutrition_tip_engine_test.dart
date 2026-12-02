import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision_capstone_project/features/onboarding/domain/entities/nutrition_targets.dart';
import 'package:nutrivision_capstone_project/features/progress/data/services/nutrition_tip_engine.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/entities/recipe.dart';

/// Tips come from the user's own numbers, name a catalog recipe only when one
/// fits, and stay quiet when there is nothing true to say.
void main() {
  const targets = NutritionTargets(
    calories: 2000,
    proteinGrams: 120,
    carbsGrams: 220,
    fatGrams: 65,
    waterMl: 2000,
  );

  TipDay day({
    int calories = 2000,
    int protein = 120,
    int carbs = 220,
    int fat = 65,
    bool breakfast = true,
  }) => TipDay(
    calories: calories,
    protein: protein,
    carbs: carbs,
    fat: fat,
    hasBreakfast: breakfast,
  );

  Recipe recipe(
    String id,
    String slot, {
    int calories = 400,
    int protein = 35,
  }) => Recipe(
    id: id,
    title: 'Recipe $id',
    description: '',
    totalTime: '',
    difficulty: '',
    proteinPerServing: '$protein g protein',
    calories: calories,
    protein: '$protein g',
    carbs: '30 g',
    fat: '10 g',
    imageUrl: '',
    ingredients: const [],
    steps: const [],
    prepTime: '',
    cookTime: '',
    mealTypes: {slot},
  );

  TipContext context({
    TipDay? today,
    List<TipDay> completed = const [],
    int logged7 = 0,
    int streak = 0,
    int water = 1500,
    int hour = 10,
    List<Recipe> recipes = const [],
  }) => TipContext(
    targets: targets,
    now: DateTime(2026, 12, 2, hour),
    today: today,
    completedDays: completed,
    loggedDaysLast7: logged7,
    streakDays: streak,
    waterMl: water,
    waterGoalMl: 2000,
    recipes: recipes,
  );

  List<String> ids(TipContext c) => [
    for (final tip in NutritionTipEngine.build(c)) tip.id,
  ];

  test('no data gives no tips', () {
    expect(NutritionTipEngine.build(context()), isEmpty);
  });

  test('low protein over several days names the numbers and a real recipe', () {
    final tips = NutritionTipEngine.build(
      context(
        completed: [for (var i = 0; i < 4; i++) day(protein: 70)],
        logged7: 4,
        recipes: [
          recipe('small', 'Dinner', protein: 22),
          recipe('best', 'Dinner', protein: 38),
          recipe('other-slot', 'Breakfast', protein: 50),
        ],
        hour: 19,
      ),
    );

    final tip = tips.firstWhere((t) => t.id == 'protein-low');
    expect(tip.body, contains('averaged 70 g'));
    expect(tip.body, contains('120 g target'));
    expect(tip.recipeId, 'best');
    expect(tip.askAiPrompt, contains('70 g'));
  });

  test('a pattern needs at least three logged days', () {
    final c = context(
      completed: [day(protein: 40), day(protein: 40)],
      logged7: 2,
    );

    expect(ids(c), isNot(contains('protein-low')));
  });

  test('no recipe is named when the catalog has none that fits', () {
    final tips = NutritionTipEngine.build(
      context(
        completed: [for (var i = 0; i < 3; i++) day(protein: 60)],
        logged7: 3,
        recipes: [recipe('heavy', 'Dinner', calories: 1400, protein: 80)],
        hour: 19,
      ),
    );

    final tip = tips.firstWhere((t) => t.id == 'protein-low');
    expect(tip.recipeId, isNull);
    expect(tip.body, isNot(contains('has ')));
  });

  test('calories over and under are told apart', () {
    final over = NutritionTipEngine.build(
      context(completed: [for (var i = 0; i < 3; i++) day(calories: 2500)]),
    );
    final under = NutritionTipEngine.build(
      context(completed: [for (var i = 0; i < 3; i++) day(calories: 1200)]),
    );

    expect(over.map((t) => t.id), contains('calories-over'));
    expect(
      over.firstWhere((t) => t.id == 'calories-over').body,
      contains('500 kcal over'),
    );
    expect(under.map((t) => t.id), contains('calories-under'));
    expect(under.map((t) => t.id), isNot(contains('calories-over')));
  });

  test('on target gives no calorie or protein tip', () {
    final c = context(
      completed: [for (var i = 0; i < 4; i++) day()],
      logged7: 4,
    );

    final shown = ids(c);
    for (final id in ['protein-low', 'calories-over', 'calories-under']) {
      expect(shown, isNot(contains(id)));
    }
  });

  test('water is flagged only in the afternoon and when really behind', () {
    expect(ids(context(water: 400, hour: 10)), isNot(contains('water-behind')));
    expect(
      ids(context(water: 1200, hour: 16)),
      isNot(contains('water-behind')),
    );
    final tips = NutritionTipEngine.build(context(water: 400, hour: 16));
    final water = tips.firstWhere((t) => t.id == 'water-behind');
    expect(water.body, contains('400 ml of your 2000 ml'));
    expect(water.routeName, 'water-tracker');
  });

  test('a skipped breakfast is reported with its count', () {
    final c = context(
      completed: [
        day(breakfast: false),
        day(breakfast: false),
        day(breakfast: false),
        day(),
      ],
      logged7: 4,
      recipes: [recipe('b', 'Breakfast', protein: 28)],
    );

    final tip = NutritionTipEngine.build(
      c,
    ).firstWhere((t) => t.id == 'breakfast-missing');
    expect(tip.body, contains('3 of your last 4'));
    expect(tip.recipeId, 'b');
  });

  test('few logged days ask for more logging; a streak is praised', () {
    expect(ids(context(logged7: 1)), contains('log-more'));
    final streak = ids(
      context(
        completed: [for (var i = 0; i < 3; i++) day()],
        logged7: 4,
        streak: 4,
      ),
    );
    expect(streak, contains('streak'));
    expect(streak, isNot(contains('log-more')));
  });

  test('at most three tips, the most useful first', () {
    final c = context(
      today: day(protein: 20),
      completed: [
        for (var i = 0; i < 4; i++)
          day(calories: 2600, protein: 50, fat: 100, breakfast: false),
      ],
      logged7: 5,
      streak: 5,
      water: 100,
      hour: 18,
      recipes: [recipe('r', 'Dinner')],
    );

    final tips = NutritionTipEngine.build(c);

    expect(tips, hasLength(3));
    expect(tips.first.id, 'protein-low');
    expect(tips.map((t) => t.id), contains('calories-over'));
  });
}
