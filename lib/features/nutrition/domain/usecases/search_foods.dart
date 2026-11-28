import '../entities/food_nutrition_item.dart';
import '../repositories/nutrition_repository.dart';

/// Searches reference foods by name or category.
class SearchFoods {
  const SearchFoods(this._repository);

  final NutritionRepository _repository;

  Future<List<FoodNutritionItem>> call(String query) =>
      _repository.searchFoods(query);
}
