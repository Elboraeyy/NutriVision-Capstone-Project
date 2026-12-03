import '../entities/food_nutrition_item.dart';

/// Checks a food name the user typed with the AI service: corrects the name
/// and estimates typical nutrition per 100 g. Only the name is sent.
abstract interface class FoodEstimateRepository {
  /// The checked food, or null when [name] is not a food or drink.
  /// Throws `FoodEstimateException` when the check is not possible.
  Future<FoodNutritionItem?> estimate(String name);
}
