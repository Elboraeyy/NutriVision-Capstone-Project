import '../entities/daily_meal_plan.dart';
import '../entities/planned_meal.dart';

/// Repository interface for fetching, generating, and updating meal plans.
abstract class MealPlanRepository {
  Stream<void> get changes;
  Future<void> initialize();
  Future<DailyMealPlan> getMealPlanForDate(DateTime date);

  /// Builds an unsaved draft with one [DailyMealPlan] per day, starting at
  /// [startDate] and covering [durationDays] consecutive dates. Every meal id
  /// in the draft is unique across all of its days. With
  /// [includeAiRecipes] (the user allows sharing their context with the AI),
  /// recipes the AI writes are mixed with catalog ones.
  Future<List<DailyMealPlan>> generateAiPlan({
    required String goal,
    required DateTime startDate,
    required int durationDays,
    required List<String> availableFoods,
    required String mealPattern,
    bool includeAiRecipes = false,
  });

  /// Another meal for the slot of [mealId]. With [includeAiRecipes] (the
  /// user allows sharing their context with the AI), AI-written meals that
  /// fit the user's targets alternate with catalog ones. A meal never comes
  /// back once shown for [mealId], starting with [currentTitle].
  Future<PlannedMeal> cycleAlternativeMeal(
    String mealId, {
    bool includeAiRecipes = false,
    String? currentTitle,
  });

  /// Replaces only the meal with [mealId] in the plan saved for [date].
  Future<void> replaceMeal(DateTime date, String mealId, PlannedMeal newMeal);
  Future<void> addMealToDate(DateTime date, PlannedMeal meal);

  /// Saves every day of an approved draft into the active schedule.
  Future<void> approvePlan(List<DailyMealPlan> days);

  /// Plans the meals of [from] on every day of [to], replacing what was
  /// planned there. Eaten checks are not copied. Throws a [StateError] when
  /// nothing is planned on [from].
  Future<void> copyDay(DateTime from, List<DateTime> to);
}
