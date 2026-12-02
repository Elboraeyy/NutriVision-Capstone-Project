import '../../../../core/utils/allergens.dart';
import '../../domain/entities/recipe.dart';
import '../../domain/entities/recipe_ingredient.dart';
import '../../domain/entities/recipe_step.dart';
import '../models/ingredient_dto.dart';
import '../models/meal_dto.dart';
import '../models/preparation_step_dto.dart';

/// Maps catalog DTOs to the [Recipe] domain entity.
///
/// Only values present in the catalog are mapped. Fields the catalog does not
/// store (preparation/cooking time, difficulty) are left empty instead of
/// being guessed, and the UI already hides empty values. Allergens are the
/// exception: the catalog has none, so they are detected from the ingredient
/// names, because an empty set would wrongly mean "safe".
abstract final class MealRecipeMapper {
  /// Meal-slot names the app plans around. A catalog `category` or tag is
  /// treated as a meal type only when it is exactly one of these names.
  static const mealSlots = ['Breakfast', 'Lunch', 'Dinner', 'Snack'];

  /// Placeholder quantity used by the catalog when the amount is already part
  /// of the ingredient name.
  static const _asListed = 'as listed';

  static Recipe toRecipe(MealDto dto) {
    final tags = _tagNames(dto);
    final protein = _grams(dto.proteinG);
    return Recipe(
      // Database id preserved as-is.
      id: dto.id,
      title: dto.name,
      description: dto.description ?? '',
      totalTime: '',
      difficulty: '',
      prepTime: '',
      cookTime: '',
      proteinPerServing: protein.isEmpty ? '' : '$protein protein',
      calories: dto.caloriesKcal?.round() ?? 0,
      protein: protein,
      carbs: _grams(dto.carbohydratesG),
      fat: _grams(dto.fatG),
      imageUrl: dto.imageUrl ?? '',
      ingredients: dto.ingredients.map(toIngredient).toList(growable: false),
      steps: toSteps(dto.preparationSteps),
      tagline: _tagline(dto),
      categories: [?dto.category],
      // The catalog stores no allergen data: detect it from the title and the
      // ingredient names (conservatively; see Allergens).
      allergens: Allergens.detect([
        dto.name,
        ...dto.ingredients.map((i) => i.name),
      ]),
      dietaryTags: tags.map(normalizeTag).toSet(),
      mealTypes: _mealTypes(dto.category, tags),
      cuisine: dto.cuisine ?? '',
      tags: tags,
      servings: dto.servings,
      isNutritionEstimate: dto.isEstimate ?? false,
    );
  }

  /// The ingredient name is kept verbatim (it usually already contains the
  /// amount). For the "name · amount" layout, an amount at the end of the
  /// stored name (`fava beans 250 g`) is shown on the right (`fava beans` |
  /// `250 g`); the text is only split, never changed or completed.
  ///
  /// A separate `quantity` is shown only when it is a real value: never the
  /// `as listed` placeholder, and never when the name already contains it.
  static RecipeIngredient toIngredient(IngredientDto dto) {
    final quantity = dto.quantity?.trim() ?? '';
    final lowerQuantity = quantity.toLowerCase();
    final showQuantity =
        quantity.isNotEmpty &&
        lowerQuantity != _asListed &&
        !dto.name.toLowerCase().contains(lowerQuantity);
    if (showQuantity) {
      return RecipeIngredient(name: capitalize(dto.name), amount: quantity);
    }
    final match = _trailingAmount.firstMatch(dto.name);
    if (match == null) {
      return RecipeIngredient(name: capitalize(dto.name), amount: '');
    }
    return RecipeIngredient(
      name: capitalize(match.namedGroup('name')!),
      amount: match.namedGroup('amount')!,
    );
  }

  /// Upper-cases only the first letter for display (`fava beans` →
  /// `Fava beans`); the rest of the stored text is unchanged.
  static String capitalize(String text) {
    if (text.isEmpty) return text;
    return text[0].toUpperCase() + text.substring(1);
  }

  static const _number = r'(?:\d+(?:[.,/]\d+)?|[¼½¾⅓⅔⅛])';

  /// `<name> <number>[ - <number>][ <unit word>][ <unit word>]` at the end of
  /// the stored name, e.g. `fava beans 250 g`, `eggs 2`, `onion 1 medium`,
  /// `water 1-2 cups`. The name part must end with a letter or `)`, so
  /// numbers inside names (`vitamin b12`) stay put.
  static final _trailingAmount = RegExp(
    '^(?<name>.*[A-Za-zÀ-ɏ)])\\s+'
    '(?<amount>$_number(?:\\s?$_number)?'
    '(?:\\s*(?:-|–|to)\\s*$_number)?'
    '(?:\\s*[A-Za-z%][A-Za-z.%]{0,11}){0,2})\$',
    unicode: true,
  );

  /// Steps ordered by `step_number` (then row id for stability). The catalog
  /// has no step titles, so the title stays empty. Instructions start with a
  /// capital letter for display.
  static List<RecipeStep> toSteps(List<PreparationStepDto> steps) {
    final ordered = [...steps]
      ..sort((a, b) {
        final byNumber = a.stepNumber.compareTo(b.stepNumber);
        return byNumber != 0 ? byNumber : a.id.compareTo(b.id);
      });
    return ordered
        .map(
          (step) => RecipeStep(
            number: '${step.stepNumber}',
            title: '',
            // Only the first letter is capitalized; wording is unchanged.
            description: capitalize(step.instruction),
          ),
        )
        .toList(growable: false);
  }

  /// `Gluten Free` → `gluten-free`, matching the diet keys used by
  /// [Recipe.matchesDiet].
  static String normalizeTag(String tag) =>
      tag.trim().toLowerCase().replaceAll(RegExp(r'[\s_]+'), '-');

  static List<String> _tagNames(MealDto dto) {
    final seen = <String>{};
    final names = <String>[];
    for (final mealTag in dto.mealTags) {
      final name = mealTag.tag?.name;
      if (name != null && seen.add(name.toLowerCase())) names.add(name);
    }
    return List.unmodifiable(names);
  }

  static Set<String> _mealTypes(String? category, List<String> tags) {
    final result = <String>{};
    for (final value in [?category, ...tags]) {
      for (final slot in mealSlots) {
        if (value.trim().toLowerCase() == slot.toLowerCase()) result.add(slot);
      }
    }
    return result;
  }

  static String _grams(double? value) =>
      value == null ? '' : '${value.round()} g';

  static String _tagline(MealDto dto) {
    final servings = dto.servings;
    return [
      ?dto.cuisine,
      if (servings != null && servings > 0)
        servings == 1 ? 'Serves 1' : 'Serves $servings',
    ].join(' · ');
  }
}
