import 'catalog_json.dart';
import 'ingredient_dto.dart';
import 'meal_tag_dto.dart';
import 'preparation_step_dto.dart';

/// Row of the `meals` table with its embedded `ingredients`,
/// `preparation_steps`, and `meal_tags` (→ `tags`) relations.
class MealDto {
  const MealDto({
    required this.id,
    required this.name,
    this.slug,
    this.cuisine,
    this.category,
    this.description,
    this.servings,
    this.caloriesKcal,
    this.proteinG,
    this.carbohydratesG,
    this.fatG,
    this.imagePath,
    this.imageUrl,
    this.isEstimate,
    this.ingredients = const [],
    this.preparationSteps = const [],
    this.mealTags = const [],
  });

  /// Throws a [FormatException] when a required field is missing.
  factory MealDto.fromJson(Map<String, dynamic> json) => MealDto(
    id: CatalogJson.requireString(json, 'id'),
    slug: CatalogJson.optionalString(json, 'slug'),
    name: CatalogJson.requireString(json, 'name'),
    cuisine: CatalogJson.optionalString(json, 'cuisine'),
    category: CatalogJson.optionalString(json, 'category'),
    description: CatalogJson.optionalString(json, 'description'),
    servings: CatalogJson.optionalInt(json, 'servings'),
    caloriesKcal: CatalogJson.optionalDouble(json, 'calories_kcal'),
    proteinG: CatalogJson.optionalDouble(json, 'protein_g'),
    carbohydratesG: CatalogJson.optionalDouble(json, 'carbohydrates_g'),
    fatG: CatalogJson.optionalDouble(json, 'fat_g'),
    imagePath: CatalogJson.optionalString(json, 'image_path'),
    imageUrl: CatalogJson.optionalString(json, 'image_url'),
    isEstimate: CatalogJson.optionalBool(json, 'is_estimate'),
    ingredients: CatalogJson.rows(
      json,
      'ingredients',
    ).map(IngredientDto.fromJson).toList(growable: false),
    preparationSteps: CatalogJson.rows(
      json,
      'preparation_steps',
    ).map(PreparationStepDto.fromJson).toList(growable: false),
    mealTags: CatalogJson.rows(
      json,
      'meal_tags',
    ).map(MealTagDto.fromJson).toList(growable: false),
  );

  /// PostgREST `select` that fetches a meal and its catalog relations in one
  /// request.
  static const selectQuery =
      'id, slug, name, cuisine, category, description, servings, '
      'calories_kcal, protein_g, carbohydrates_g, fat_g, image_path, '
      'image_url, is_estimate, '
      'ingredients(id, name, quantity), '
      'preparation_steps(id, step_number, instruction), '
      'meal_tags(tag_id, tags(id, name))';

  final String id;
  final String? slug;
  final String name;
  final String? cuisine;
  final String? category;
  final String? description;
  final int? servings;
  final double? caloriesKcal;
  final double? proteinG;
  final double? carbohydratesG;
  final double? fatG;

  /// Storage object path. Kept for reference only; the UI uses [imageUrl].
  final String? imagePath;

  /// Direct public URL in the `meal-images` bucket.
  final String? imageUrl;
  final bool? isEstimate;
  final List<IngredientDto> ingredients;
  final List<PreparationStepDto> preparationSteps;
  final List<MealTagDto> mealTags;
}
