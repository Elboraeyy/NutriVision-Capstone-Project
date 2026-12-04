import '../repositories/nutrition_repository.dart';

/// Stars or unstars a food; returns the updated favorite ids.
class ToggleFavoriteFood {
  const ToggleFavoriteFood(this._repository);

  final NutritionRepository _repository;

  Future<Set<String>> call(String foodId) =>
      _repository.toggleFavoriteFood(foodId);
}
