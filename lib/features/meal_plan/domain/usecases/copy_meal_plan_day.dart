import '../repositories/meal_plan_repository.dart';

/// Plans the meals of one day on other days (audit improvement,
/// 2026-12-03), replacing what was planned there.
class CopyMealPlanDay {
  const CopyMealPlanDay(this.repository);

  final MealPlanRepository repository;

  Future<void> call(DateTime from, List<DateTime> to) =>
      repository.copyDay(from, to);
}
