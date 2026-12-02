import '../../../recommendations/domain/entities/recipe.dart';

/// Orders recipes for the Home suggestion card: right for the time of day,
/// within the calories left, useful for the protein still missing, and not
/// something the user just ate. Pure and deterministic.
abstract final class HomeSuggestionRanker {
  /// How many top recipes "Swap" cycles through.
  static const swapPool = 8;

  /// [recipes] best first. [recentRecipeIds] are recipes logged in the last
  /// days (they rank lower, so the card does not repeat them).
  static List<Recipe> rank(
    List<Recipe> recipes, {
    required String slot,
    required int remainingCalories,
    required int remainingProtein,
    Set<String> recentRecipeIds = const {},
  }) {
    double score(Recipe r) {
      var points = 0.0;
      if (r.mealTypes.any((t) => t.toLowerCase() == slot.toLowerCase())) {
        points += 30;
      } else if (r.mealTypes.isEmpty) {
        // The catalog does not say: neither a match nor a mismatch.
        points += 10;
      }
      if (remainingCalories > 0) {
        if (r.calories <= remainingCalories) {
          points += 20;
        } else if (r.calories > remainingCalories + 100) {
          points -= 40;
        }
      } else {
        // The day's calories are used up: prefer light ideas.
        points -= r.calories / 50;
      }
      if (remainingProtein > 0) {
        final useful = r.proteinGrams < remainingProtein
            ? r.proteinGrams
            : remainingProtein;
        points += useful / remainingProtein * 20;
      }
      if (recentRecipeIds.contains(r.id)) points -= 50;
      return points;
    }

    final scored =
        [
          for (var i = 0; i < recipes.length; i++)
            (recipes[i], score(recipes[i]), i),
        ]..sort(
          (a, b) => b.$2 != a.$2 ? b.$2.compareTo(a.$2) : a.$3.compareTo(b.$3),
        );
    return [for (final item in scored) item.$1];
  }
}
