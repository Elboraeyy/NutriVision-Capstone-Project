import 'catalog_json.dart';

/// Row of the `ingredients` table.
///
/// `name` already carries the ingredient and usually its amount (for example
/// `fava beans 250 g`); `quantity` is often the placeholder `as listed`.
class IngredientDto {
  const IngredientDto({
    required this.id,
    required this.mealId,
    required this.name,
    this.quantity,
  });

  factory IngredientDto.fromJson(Map<String, dynamic> json) => IngredientDto(
    id: CatalogJson.requireInt(json, 'id'),
    mealId: CatalogJson.optionalString(json, 'meal_id'),
    name: CatalogJson.requireString(json, 'name'),
    quantity: CatalogJson.optionalString(json, 'quantity'),
  );

  final int id;

  /// Null when the row is embedded under its meal and the column is omitted.
  final String? mealId;
  final String name;
  final String? quantity;
}
