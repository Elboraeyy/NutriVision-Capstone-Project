import '../models/meal_dto.dart';

/// Raised when the remote meal catalog cannot be read.
///
/// [toString] returns a short user-safe message; [cause] keeps the original
/// error for debugging and is never shown in the UI.
class MealCatalogException implements Exception {
  const MealCatalogException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => message;
}

/// Read-only access to the meal catalog (`meals`, `ingredients`,
/// `preparation_steps`, `tags`, `meal_tags`).
abstract class MealCatalogRemoteDataSource {
  /// All catalog meals with their ingredients, steps, and tags.
  ///
  /// Throws [MealCatalogException] when the request fails.
  Future<List<MealDto>> fetchMeals();
}
