import 'package:nutrivision_capstone_project/features/meal_plan/data/repositories/in_memory_meal_plan_repository.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/entities/daily_meal_plan.dart';

/// Generates a one-day catalog plan for [date], approves it, and returns the
/// saved day, as a user does with Generate plan. A day nobody planned is
/// empty, so tests of a planned day start here.
Future<DailyMealPlan> approveCatalogDay(
  InMemoryMealPlanRepository repository,
  DateTime date, {
  String mealPattern = '3 meals + 1 snack',
}) async {
  final days = await repository.generateAiPlan(
    goal: 'Eat healthier',
    startDate: date,
    durationDays: 1,
    availableFoods: const [],
    mealPattern: mealPattern,
  );
  await repository.approvePlan(days);
  return repository.getMealPlanForDate(date);
}
