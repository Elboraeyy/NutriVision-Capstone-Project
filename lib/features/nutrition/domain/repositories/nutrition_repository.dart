import '../entities/food_nutrition_item.dart';

/// Abstract domain contract for looking up food items, reference macros,
/// and per-user favorite foods.
abstract interface class NutritionRepository {
  Future<List<FoodNutritionItem>> getAllFoods();
  Future<List<FoodNutritionItem>> searchFoods(String query);
  Future<FoodNutritionItem?> findBestMatch(String foodName);
  Future<Set<String>> getFavoriteFoodIds();
  Future<Set<String>> toggleFavoriteFood(String foodId);

  /// Emits after the favorite food ids change: this device's toggles and,
  /// when they are synced, another device's changes. Read the new set with
  /// [getFavoriteFoodIds].
  Stream<void> get favoriteFoodsChanges;
}
