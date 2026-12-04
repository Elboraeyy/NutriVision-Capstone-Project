import '../../../../core/utils/allergens.dart';
import 'recipe_ingredient.dart';
import 'recipe_step.dart';

/// Business entity representing a culinary recipe with macro breakdowns,
/// cooking steps, dietary tags, and allergen metadata.
class Recipe {
  const Recipe({
    required this.id,
    required this.title,
    required this.description,
    required this.totalTime,
    required this.difficulty,
    required this.proteinPerServing,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.imageUrl,
    required this.ingredients,
    required this.steps,
    required this.prepTime,
    required this.cookTime,
    this.tagline = 'Per serving · Fresh, bright & satisfying',
    this.isFeatured = false,
    this.isSaved = false,
    this.categories = const ['High Protein', 'Easy'],
    this.allergens = const {},
    this.dietaryTags = const {},
    this.mealTypes = const {'Lunch', 'Dinner'},
    this.cuisine = '',
    this.tags = const [],
    this.servings,
    this.isNutritionEstimate = false,
  });

  final String id;
  final String title;
  final String description;
  final String totalTime;
  final String difficulty;
  final String proteinPerServing;
  final int calories;
  final String protein;
  final String carbs;
  final String fat;
  final String imageUrl;
  final List<RecipeIngredient> ingredients;
  final List<RecipeStep> steps;
  final String prepTime;
  final String cookTime;
  final String tagline;
  final bool isFeatured;
  final bool isSaved;
  final List<String> categories;
  final Set<String> allergens;
  final Set<String> dietaryTags;
  final Set<String> mealTypes;

  /// Cuisine label from the catalog (for example `Egyptian`); empty when
  /// unknown. Kept separate from [categories] and [tags].
  final String cuisine;

  /// Catalog tag names exactly as stored, in catalog order.
  final List<String> tags;

  /// Number of servings the recipe makes; null when unknown.
  final int? servings;

  /// True when the catalog marks the nutrition values as estimates.
  final bool isNutritionEstimate;

  int get proteinGrams => _parseGrams(protein);
  int get carbsGrams => _parseGrams(carbs);
  int get fatGrams => _parseGrams(fat);

  static int _parseGrams(String value) {
    final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
    return int.tryParse(digits) ?? 0;
  }

  /// Returns true when none of the recipe's known [allergens] is one of
  /// [userAllergies] ("Dairy" and "Milk" are the same). Catalog recipes
  /// list allergens detected from their ingredient names, so this is only as
  /// complete as those names. An allergy the user added themselves is
  /// matched against the title and ingredient names.
  bool isSafeFor(Set<String> userAllergies) =>
      !Allergens.conflicts(allergens, userAllergies) &&
      Allergens.mentioned([
        title,
        for (final i in ingredients) i.name,
      ], userAllergies).isEmpty;

  /// Returns true when the recipe satisfies the user's primary dietary pattern.
  bool matchesDiet(Set<String> userDiets) {
    if (userDiets.isEmpty || userDiets.contains('No preference')) return true;
    if (userDiets.contains('Vegan')) {
      return dietaryTags.contains('vegan');
    }
    if (userDiets.contains('Vegetarian')) {
      return dietaryTags.contains('vegetarian') ||
          dietaryTags.contains('vegan');
    }
    if (userDiets.contains('Pescatarian')) {
      return dietaryTags.contains('pescatarian') ||
          dietaryTags.contains('vegetarian') ||
          dietaryTags.contains('vegan');
    }
    return true;
  }

  Recipe copyWith({
    String? id,
    String? title,
    String? description,
    String? totalTime,
    String? difficulty,
    String? proteinPerServing,
    int? calories,
    String? protein,
    String? carbs,
    String? fat,
    String? imageUrl,
    List<RecipeIngredient>? ingredients,
    List<RecipeStep>? steps,
    String? prepTime,
    String? cookTime,
    String? tagline,
    bool? isFeatured,
    bool? isSaved,
    List<String>? categories,
    Set<String>? allergens,
    Set<String>? dietaryTags,
    Set<String>? mealTypes,
    String? cuisine,
    List<String>? tags,
    int? servings,
    bool? isNutritionEstimate,
  }) {
    return Recipe(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      totalTime: totalTime ?? this.totalTime,
      difficulty: difficulty ?? this.difficulty,
      proteinPerServing: proteinPerServing ?? this.proteinPerServing,
      calories: calories ?? this.calories,
      protein: protein ?? this.protein,
      carbs: carbs ?? this.carbs,
      fat: fat ?? this.fat,
      imageUrl: imageUrl ?? this.imageUrl,
      ingredients: ingredients ?? this.ingredients,
      steps: steps ?? this.steps,
      prepTime: prepTime ?? this.prepTime,
      cookTime: cookTime ?? this.cookTime,
      tagline: tagline ?? this.tagline,
      isFeatured: isFeatured ?? this.isFeatured,
      isSaved: isSaved ?? this.isSaved,
      categories: categories ?? this.categories,
      allergens: allergens ?? this.allergens,
      dietaryTags: dietaryTags ?? this.dietaryTags,
      mealTypes: mealTypes ?? this.mealTypes,
      cuisine: cuisine ?? this.cuisine,
      tags: tags ?? this.tags,
      servings: servings ?? this.servings,
      isNutritionEstimate: isNutritionEstimate ?? this.isNutritionEstimate,
    );
  }
}
