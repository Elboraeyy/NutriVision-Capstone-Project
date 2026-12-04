import 'catalog_json.dart';

/// Row of the `preparation_steps` table.
class PreparationStepDto {
  const PreparationStepDto({
    required this.id,
    required this.mealId,
    required this.stepNumber,
    required this.instruction,
  });

  factory PreparationStepDto.fromJson(Map<String, dynamic> json) =>
      PreparationStepDto(
        id: CatalogJson.requireInt(json, 'id'),
        mealId: CatalogJson.optionalString(json, 'meal_id'),
        stepNumber: CatalogJson.requireInt(json, 'step_number'),
        instruction: CatalogJson.requireString(json, 'instruction'),
      );

  final int id;

  /// Null when the row is embedded under its meal and the column is omitted.
  final String? mealId;
  final int stepNumber;
  final String instruction;
}
