import '../entities/logged_meal.dart';

/// Abstract contract for meal storage and retrieval operations.
abstract class MealsRepository {
  /// Emits whenever meals are added, edited, deleted, or reloaded.
  Stream<void> get changes;

  Future<void> initialize();
  Future<List<LoggedMeal>> getRecentMeals();
  Future<List<LoggedMeal>> getMealsForDate(DateTime date);
  Future<List<LoggedMeal>> getMealsInRange(
    DateTime startInclusive,
    DateTime endInclusive,
  );
  Future<LoggedMeal?> getMealById(String id);
  Future<void> saveMeal(LoggedMeal meal);
  Future<void> deleteMeal(String id);
}
