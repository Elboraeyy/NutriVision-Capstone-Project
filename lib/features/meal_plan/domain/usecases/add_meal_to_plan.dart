import '../entities/planned_meal.dart';
import '../repositories/meal_plan_repository.dart';

/// Adds a recipe or meal to a specific calendar date inside the meal plan.
class AddMealToPlan {
  const AddMealToPlan(this.repository);

  final MealPlanRepository repository;

  Future<void> call(DateTime date, PlannedMeal meal) =>
      repository.addMealToDate(date, meal);
}
