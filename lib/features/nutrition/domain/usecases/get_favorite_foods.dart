import '../repositories/nutrition_repository.dart';

/// The signed-in user's favorite food ids.
class GetFavoriteFoods {
  const GetFavoriteFoods(this._repository);

  final NutritionRepository _repository;

  Future<Set<String>> call() => _repository.getFavoriteFoodIds();
}
