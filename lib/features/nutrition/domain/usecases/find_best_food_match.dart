import '../entities/food_nutrition_item.dart';
import '../repositories/nutrition_repository.dart';

/// Finds the reference food that best matches a food [name] (for example one
/// recognized from a photo), or null when none matches.
class FindBestFoodMatch {
  const FindBestFoodMatch(this._repository);

  final NutritionRepository _repository;

  Future<FoodNutritionItem?> call(String name) =>
      _repository.findBestMatch(name);
}
