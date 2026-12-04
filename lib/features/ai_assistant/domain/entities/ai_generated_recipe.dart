import '../../../../core/utils/allergens.dart';

/// One ingredient of an [AiGeneratedRecipe].
class AiGeneratedIngredient {
  const AiGeneratedIngredient({required this.name, required this.quantity});

  final String name;
  final String quantity;

  Map<String, Object?> toJson() => {'name': name, 'quantity': quantity};
}

/// A recipe written by the AI itself, not taken from the catalog. It always
/// has ingredients with quantities and cooking steps; its nutrition values
/// are estimates. It is never stored in the catalog.
class AiGeneratedRecipe {
  const AiGeneratedRecipe({
    required this.title,
    required this.description,
    required this.servings,
    required this.calories,
    required this.proteinGrams,
    required this.carbsGrams,
    required this.fatGrams,
    required this.mealTypes,
    required this.ingredients,
    required this.steps,
  });

  final String title;
  final String description;
  final int servings;
  final int calories;
  final int proteinGrams;
  final int carbsGrams;
  final int fatGrams;

  /// Subset of Breakfast, Lunch, Dinner, Snack.
  final List<String> mealTypes;
  final List<AiGeneratedIngredient> ingredients;
  final List<String> steps;

  static const _slots = {'breakfast', 'lunch', 'dinner', 'snack'};

  /// Allergens found in the title and ingredient names (only as complete as
  /// what is listed).
  Set<String> get allergens => Allergens.detect([
    title,
    for (final ingredient in ingredients) ingredient.name,
  ]);

  Map<String, Object?> toJson() => {
    'title': title,
    'description': description,
    'servings': servings,
    'calories': calories,
    'proteinG': proteinGrams,
    'carbsG': carbsGrams,
    'fatG': fatGrams,
    'mealTypes': mealTypes,
    'ingredients': [for (final i in ingredients) i.toJson()],
    'steps': steps,
  };

  /// Reads [raw] (from the proxy or the saved chat history) and returns null
  /// when it is not a complete recipe: a title, at least two ingredients with
  /// names and quantities, at least two steps, and sane numbers.
  static AiGeneratedRecipe? tryParse(Object? raw) {
    if (raw is! Map) return null;
    String? text(Object? v, int max) {
      if (v is! String) return null;
      final t = v.trim();
      return t.isEmpty ? null : (t.length > max ? t.substring(0, max) : t);
    }

    int? number(Object? v, int min, int max) {
      if (v is! num || !v.isFinite) return null;
      final n = v.round();
      return n < min || n > max ? null : n;
    }

    final title = text(raw['title'], 120);
    final servings = number(raw['servings'], 1, 20);
    final calories = number(raw['calories'], 20, 3000);
    final protein = number(raw['proteinG'], 0, 300);
    final carbs = number(raw['carbsG'], 0, 500);
    final fat = number(raw['fatG'], 0, 300);
    if (title == null ||
        servings == null ||
        calories == null ||
        protein == null ||
        carbs == null ||
        fat == null) {
      return null;
    }

    final ingredients = <AiGeneratedIngredient>[];
    final rawIngredients = raw['ingredients'];
    if (rawIngredients is List) {
      for (final item in rawIngredients.take(25)) {
        if (item is! Map) continue;
        final name = text(item['name'], 80);
        final quantity = text(item['quantity'], 40);
        if (name != null && quantity != null) {
          ingredients.add(
            AiGeneratedIngredient(name: name, quantity: quantity),
          );
        }
      }
    }
    final steps = <String>[];
    final rawSteps = raw['steps'];
    if (rawSteps is List) {
      for (final item in rawSteps.take(15)) {
        final step = text(item, 400);
        if (step != null) steps.add(step);
      }
    }
    if (ingredients.length < 2 || steps.length < 2) return null;

    final types = <String>[];
    final rawTypes = raw['mealTypes'];
    if (rawTypes is List) {
      for (final item in rawTypes) {
        if (item is String && _slots.contains(item.trim().toLowerCase())) {
          final t = item.trim();
          types.add('${t[0].toUpperCase()}${t.substring(1).toLowerCase()}');
        }
      }
    }
    return AiGeneratedRecipe(
      title: title,
      description: text(raw['description'], 200) ?? '',
      servings: servings,
      calories: calories,
      proteinGrams: protein,
      carbsGrams: carbs,
      fatGrams: fat,
      mealTypes: types,
      ingredients: ingredients,
      steps: steps,
    );
  }
}
