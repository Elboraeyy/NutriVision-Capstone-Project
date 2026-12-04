class HomeDashboard {
  const HomeDashboard({
    required this.dayLabel,
    this.greetingLabel = 'Welcome back, ',
    required this.nutrition,
    required this.water,
    this.recentMeal,
    this.suggestion,
    this.hasLoggedMeals = true,
  });

  final String dayLabel;
  final String greetingLabel;
  final NutritionSummary nutrition;
  final WaterSummary water;
  final RecentMeal? recentMeal;
  final MealSuggestion? suggestion;

  /// Whether the user has ever logged a meal. A new user (false) sees the
  /// "Get started" card on Home.
  final bool hasLoggedMeals;
}

class NutritionSummary {
  const NutritionSummary({
    required this.consumedCalories,
    required this.remainingCalories,
    required this.goalCalories,
    required this.protein,
    required this.carbs,
    required this.fat,
  });

  final int consumedCalories;
  final int remainingCalories;
  final int goalCalories;
  final MacroSummary protein;
  final MacroSummary carbs;
  final MacroSummary fat;

  double get caloriesProgress => goalCalories > 0
      ? (consumedCalories / goalCalories).clamp(0.0, 1.0)
      : 0.0;

  int get overCalories =>
      consumedCalories > goalCalories ? consumedCalories - goalCalories : 0;
}

class MacroSummary {
  const MacroSummary({
    required this.label,
    required this.consumed,
    required this.goal,
  });

  final String label;
  final int consumed;
  final int goal;
}

class WaterSummary {
  const WaterSummary({required this.consumedMl, required this.goalMl});

  final int consumedMl;
  final int goalMl;
}

class RecentMeal {
  const RecentMeal({
    this.id = '',
    required this.title,
    required this.time,
    required this.calories,
    this.imageUrl = '',
  });

  final String id;
  final String title;
  final String time;
  final int calories;
  final String imageUrl;
}

class MealSuggestion {
  const MealSuggestion({
    this.recipeId = '',
    required this.title,
    required this.description,
    required this.calories,
    required this.proteinGrams,
    required this.carbsGrams,
    required this.fatGrams,
    required this.tag,
    this.imageUrl = '',
  });

  final String recipeId;
  final String title;
  final String description;
  final int calories;
  final int proteinGrams;
  final int carbsGrams;
  final int fatGrams;
  final String tag;
  final String imageUrl;
}
