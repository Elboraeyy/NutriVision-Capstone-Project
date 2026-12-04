import '../entities/food_nutrition_item.dart';
import '../repositories/food_estimate_repository.dart';

/// Corrects a typed food name and estimates its nutrition per 100 g with the
/// AI service; null when the name is not a food or drink.
class EstimateFoodNutrition {
  const EstimateFoodNutrition(this._repository);

  final FoodEstimateRepository _repository;

  Future<FoodNutritionItem?> call(String name) => _repository.estimate(name);
}
