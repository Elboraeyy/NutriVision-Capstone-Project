import '../entities/recipe.dart';

/// Abstract repository contract for fetching recipes and recommendations.
abstract class RecommendationsRepository {
  Stream<void> get changes;
  Future<void> initialize();
  Future<List<Recipe>> getRecommendedRecipes();
  Future<Recipe?> getRecipeById(String id);
  Future<List<Recipe>> searchRecipes({
    String? query,
    List<String>? ingredients,
    int? maxCalories,
    int? minProtein,
  });
  Future<void> toggleSaveRecipe(String id);

  /// Saved recipes, most recently saved first.
  Future<List<Recipe>> getSavedRecipes();
}
