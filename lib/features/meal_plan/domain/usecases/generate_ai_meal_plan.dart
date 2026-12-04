import '../entities/daily_meal_plan.dart';
import '../repositories/meal_plan_repository.dart';

/// Generates a personalized multi-day meal plan draft based on goals and
/// restrictions. The result holds one day per requested day, in date order.
class GenerateAiMealPlan {
  const GenerateAiMealPlan(this.repository);

  final MealPlanRepository repository;

  Future<List<DailyMealPlan>> call({
    required String goal,
    required DateTime startDate,
    required int durationDays,
    required List<String> availableFoods,
    required String mealPattern,
    bool includeAiRecipes = false,
  }) {
    return repository.generateAiPlan(
      goal: goal,
      startDate: startDate,
      durationDays: durationDays < 1 ? 1 : durationDays,
      availableFoods: availableFoods,
      mealPattern: mealPattern,
      includeAiRecipes: includeAiRecipes,
    );
  }
}
