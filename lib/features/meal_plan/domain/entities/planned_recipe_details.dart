/// One ingredient of an AI-written plan recipe.
class PlannedIngredient {
  const PlannedIngredient({required this.name, required this.amount});

  final String name;
  final String amount;

  Map<String, Object?> toJson() => {'name': name, 'amount': amount};

  static PlannedIngredient? fromJson(Object? json) {
    if (json is! Map) return null;
    final name = json['name'];
    final amount = json['amount'];
    if (name is! String || amount is! String || name.trim().isEmpty) {
      return null;
    }
    return PlannedIngredient(name: name, amount: amount);
  }
}

/// The recipe of a planned meal that the AI wrote (not from the catalog),
/// kept with the plan so it can be cooked from later (owner request,
/// 2026-12-04). Its values are estimates.
class PlannedRecipeDetails {
  const PlannedRecipeDetails({
    required this.description,
    required this.servings,
    required this.ingredients,
    required this.steps,
    this.allergens = const {},
  });

  final String description;
  final int servings;
  final List<PlannedIngredient> ingredients;
  final List<String> steps;

  /// Allergens found in the title and ingredient names.
  final Set<String> allergens;

  Map<String, Object?> toJson() => {
    'description': description,
    'servings': servings,
    'ingredients': [for (final i in ingredients) i.toJson()],
    'steps': steps,
    'allergens': allergens.toList(),
  };

  /// Null when [json] is not a complete recipe.
  static PlannedRecipeDetails? fromJson(Object? json) {
    if (json is! Map) return null;
    final rawIngredients = json['ingredients'];
    final rawSteps = json['steps'];
    if (rawIngredients is! List || rawSteps is! List) return null;
    final ingredients = [
      for (final item in rawIngredients) ?PlannedIngredient.fromJson(item),
    ];
    final steps = [
      for (final step in rawSteps)
        if (step is String && step.trim().isNotEmpty) step,
    ];
    if (ingredients.isEmpty || steps.isEmpty) return null;
    final allergens = json['allergens'];
    return PlannedRecipeDetails(
      description: json['description'] as String? ?? '',
      servings: (json['servings'] as num?)?.toInt() ?? 1,
      ingredients: ingredients,
      steps: steps,
      allergens: allergens is List
          ? {
              for (final a in allergens)
                if (a is String) a,
            }
          : const {},
    );
  }
}
