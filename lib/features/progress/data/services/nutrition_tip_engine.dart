import '../../../onboarding/domain/entities/nutrition_targets.dart';
import '../../../recommendations/domain/entities/recipe.dart';
import '../../domain/entities/nutrition_tip.dart';

/// Totals of one day with at least one logged meal.
class TipDay {
  const TipDay({
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.hasBreakfast,
  });

  final int calories;
  final int protein;
  final int carbs;
  final int fat;
  final bool hasBreakfast;
}

/// Everything the tips are derived from.
class TipContext {
  const TipContext({
    required this.targets,
    required this.now,
    this.today,
    this.completedDays = const [],
    this.loggedDaysLast7 = 0,
    this.streakDays = 0,
    this.waterMl = 0,
    this.waterGoalMl = 0,
    this.recipes = const [],
    this.nextMealSlot,
  });

  final NutritionTargets targets;
  final DateTime now;

  /// The user's next meal by the order of what they ate (owner decision,
  /// 2026-12-04); the clock is used only when it is unknown.
  final String? nextMealSlot;

  /// Today so far; null when nothing is logged today.
  final TipDay? today;

  /// Logged days before today, most recent first (at most the last 7 days).
  final List<TipDay> completedDays;

  /// Days of the last 7 (today included) with a logged meal.
  final int loggedDaysLast7;
  final int streakDays;
  final int waterMl;
  final int waterGoalMl;

  /// Catalog recipes already filtered for the user's allergies and diet.
  final List<Recipe> recipes;
}

/// Turns the user's data into at most [maxTips] tips, most useful first. Pure
/// and deterministic: every tip states the numbers it is based on, and a
/// recipe is named only when the catalog has one that fits.
abstract final class NutritionTipEngine {
  static const maxTips = 3;

  /// Completed logged days needed before a pattern is called a pattern.
  static const minPatternDays = 3;

  static List<NutritionTip> build(TipContext c) {
    final scored = <(int, NutritionTip)>[];
    void add(int priority, NutritionTip? tip) {
      if (tip != null) scored.add((priority, tip));
    }

    final days = c.completedDays;
    final hasPattern = days.length >= minPatternDays;
    final avgCalories = _average(days.map((d) => d.calories));
    final avgProtein = _average(days.map((d) => d.protein));
    final avgFat = _average(days.map((d) => d.fat));
    final t = c.targets;

    if (hasPattern && avgProtein < t.proteinGrams * 0.85) {
      final recipe = _proteinRecipe(c, slot: c.nextMealSlot ?? _slotFor(c.now));
      add(
        90,
        NutritionTip(
          id: 'protein-low',
          category: 'Protein',
          headline: 'Your protein runs low',
          body:
              'Over your last ${days.length} logged days you averaged '
              '$avgProtein g of protein against a ${t.proteinGrams} g target.'
              '${_recipeSentence(recipe)}',
          recipeId: recipe?.id,
          recipeTitle: recipe?.title,
          askAiPrompt:
              'My protein averages $avgProtein g a day and my target is '
              '${t.proteinGrams} g. How can I raise it?',
        ),
      );
    } else if (c.today != null &&
        c.now.hour >= 15 &&
        c.today!.protein < t.proteinGrams * 0.6) {
      final recipe = _proteinRecipe(c, slot: c.nextMealSlot ?? _slotFor(c.now));
      add(
        70,
        NutritionTip(
          id: 'protein-today',
          category: 'Protein',
          headline: 'Protein is behind today',
          body:
              'You are at ${c.today!.protein} g of your ${t.proteinGrams} g '
              'protein target so far today.${_recipeSentence(recipe)}',
          recipeId: recipe?.id,
          recipeTitle: recipe?.title,
          askAiPrompt:
              'I have had ${c.today!.protein} g of protein today and my '
              'target is ${t.proteinGrams} g. What should I eat next?',
        ),
      );
    }

    if (hasPattern && t.calories > 0 && avgCalories > t.calories * 1.12) {
      add(
        80,
        NutritionTip(
          id: 'calories-over',
          category: 'Calories',
          headline: 'You are above your calorie target',
          body:
              'Over your last ${days.length} logged days you averaged '
              '$avgCalories kcal, ${avgCalories - t.calories} kcal over your '
              '${t.calories} kcal target. Smaller portions or a lighter '
              'snack can close the gap.',
          askAiPrompt:
              'I average $avgCalories kcal a day and my target is '
              '${t.calories} kcal. How can I bring it down?',
        ),
      );
    } else if (hasPattern && t.calories > 0 && avgCalories < t.calories * 0.7) {
      add(
        75,
        NutritionTip(
          id: 'calories-under',
          category: 'Calories',
          headline: 'Your intake is well below your target',
          body:
              'Over your last ${days.length} logged days you averaged '
              '$avgCalories kcal against a ${t.calories} kcal target. If '
              'that is not intended, a balanced snack can help. It may also '
              'mean some meals were not logged.',
          askAiPrompt:
              'I average $avgCalories kcal a day and my target is '
              '${t.calories} kcal. What could I add?',
        ),
      );
    }

    if (hasPattern && t.fatGrams > 0 && avgFat > t.fatGrams * 1.25) {
      add(
        55,
        NutritionTip(
          id: 'fat-high',
          category: 'Fat',
          headline: 'Fat is above your target',
          body:
              'Over your last ${days.length} logged days you averaged '
              '$avgFat g of fat against a ${t.fatGrams} g target.',
          askAiPrompt:
              'I average $avgFat g of fat a day and my target is '
              '${t.fatGrams} g. Which foods should I swap?',
        ),
      );
    }

    if (c.waterGoalMl > 0 &&
        c.now.hour >= 14 &&
        c.waterMl < c.waterGoalMl * 0.5) {
      add(
        60,
        NutritionTip(
          id: 'water-behind',
          category: 'Water',
          headline: 'Water is behind today',
          body:
              'You have had ${c.waterMl} ml of your ${c.waterGoalMl} ml '
              'goal so far.',
          routeName: 'water-tracker',
          routeLabel: 'Open water tracker',
        ),
      );
    }

    if (days.length >= 4) {
      final missing = days.where((d) => !d.hasBreakfast).length;
      if (missing >= (days.length * 0.6).ceil()) {
        final recipe = _proteinRecipe(c, slot: 'Breakfast');
        add(
          50,
          NutritionTip(
            id: 'breakfast-missing',
            category: 'Breakfast',
            headline: 'Breakfast is often missing',
            body:
                'No breakfast was logged on $missing of your last '
                '${days.length} logged days.${_recipeSentence(recipe)}',
            recipeId: recipe?.id,
            recipeTitle: recipe?.title,
            askAiPrompt: 'Give me a quick breakfast idea.',
          ),
        );
      }
    }

    if (c.loggedDaysLast7 > 0 && c.loggedDaysLast7 <= 2) {
      add(
        40,
        NutritionTip(
          id: 'log-more',
          category: 'Consistency',
          headline: 'Log more days for better insights',
          body:
              'Only ${c.loggedDaysLast7} of the last 7 days have logged '
              'meals, so averages and patterns are not reliable yet.',
          routeName: 'home',
          routeLabel: 'Log a meal',
        ),
      );
    }

    if (c.streakDays >= 3) {
      add(
        20,
        NutritionTip(
          id: 'streak',
          category: 'Consistency',
          headline: 'Nice streak',
          body:
              'You have logged meals ${c.streakDays} days in a row. '
              'Consistent logging makes your insights more accurate.',
        ),
      );
    }

    scored.sort((a, b) => b.$1.compareTo(a.$1));
    return [for (final item in scored.take(maxTips)) item.$2];
  }

  static int _average(Iterable<int> values) {
    final list = values.toList();
    if (list.isEmpty) return 0;
    return (list.reduce((a, b) => a + b) / list.length).round();
  }

  static String _slotFor(DateTime now) {
    final h = now.hour;
    if (h < 11) return 'Breakfast';
    if (h < 15) return 'Lunch';
    if (h < 18) return 'Snack';
    return 'Dinner';
  }

  static String _recipeSentence(Recipe? recipe) => recipe == null
      ? ''
      : ' ${recipe.title} has ${recipe.proteinGrams} g of protein for '
            '${recipe.calories} kcal.';

  /// The catalog recipe with the most protein for [slot] that is not a heavy
  /// meal (at most 45% of the day's calories), or null when none fits.
  static Recipe? _proteinRecipe(TipContext c, {required String slot}) {
    final maxCalories = c.targets.calories > 0
        ? (c.targets.calories * 0.45).round()
        : 1 << 30;
    final fitting = [
      for (final r in c.recipes)
        if (r.proteinGrams >= 15 &&
            r.calories <= maxCalories &&
            r.mealTypes.any((m) => m.toLowerCase() == slot.toLowerCase()))
          r,
    ];
    if (fitting.isEmpty) return null;
    var best = fitting.first;
    for (final r in fitting.skip(1)) {
      if (r.proteinGrams > best.proteinGrams) best = r;
    }
    return best;
  }
}
