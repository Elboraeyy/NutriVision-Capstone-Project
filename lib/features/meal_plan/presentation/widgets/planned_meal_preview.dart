import '../../../meals/domain/entities/logged_meal.dart';
import '../../../meals/domain/entities/meal_food_item.dart';
import '../../../meals/domain/entities/meal_nutrition.dart';
import '../../domain/entities/daily_meal_plan.dart';
import '../../domain/entities/planned_meal.dart';

/// Maps a planned meal to a diary-shaped [LoggedMeal]: an eaten diary entry
/// when [eaten] (logging from the plan), or a read-only "planned" preview for
/// Meal Details (`mode=planned`).
LoggedMeal plannedMealAsLoggedMeal(
  DailyMealPlan plan,
  PlannedMeal meal, {
  required bool eaten,
}) {
  final now = DateTime.now();
  final loggedDate = plan.isToday && eaten
      ? now
      : DateTime(plan.date.year, plan.date.month, plan.date.day, 12, 0);
  return LoggedMeal(
    id: eaten
        ? 'planned_log_${meal.id}_${now.microsecondsSinceEpoch}'
        : 'planned_preview_${meal.id}',
    name: meal.title,
    category: meal.type,
    timeLabel: plan.isToday
        ? 'Today · ${meal.time}'
        : '${plan.formattedDate.split(',').first} · ${meal.time}',
    servingLabel: meal.servings == 1
        ? (eaten ? '1 planned serving' : '1 serving · Planned')
        : '${meal.servingsLabel} · Planned',
    imageUrl: meal.imageUrl,
    nutrition: MealNutrition.fromTotals(
      calories: meal.calories,
      proteinGrams: meal.proteinGrams,
      carbsGrams: meal.carbsGrams,
      fatGrams: meal.fatGrams,
    ),
    foods: [
      MealFoodItem(
        name: meal.title,
        amount: '1',
        unit: 'serving',
        caloriesPer100g: meal.calories.toDouble(),
        proteinPer100g: meal.proteinGrams.toDouble(),
        carbsPer100g: meal.carbsGrams.toDouble(),
        fatPer100g: meal.fatGrams.toDouble(),
        gramsPerServing: 100,
      ),
    ],
    isEaten: eaten,
    loggedAt: loggedDate,
    // An AI-written recipe is not in the catalog: no recipe link.
    recipeId: meal.isAiGenerated ? null : meal.recipeId,
    plannedMealId: meal.id,
  );
}
