import 'catalog_json.dart';
import 'tag_dto.dart';

/// Row of the `meal_tags` join table, optionally with its embedded `tags` row.
class MealTagDto {
  const MealTagDto({required this.mealId, required this.tagId, this.tag});

  factory MealTagDto.fromJson(Map<String, dynamic> json) {
    final tagJson = CatalogJson.row(json, 'tags');
    return MealTagDto(
      mealId: CatalogJson.optionalString(json, 'meal_id'),
      tagId: CatalogJson.requireInt(json, 'tag_id'),
      tag: tagJson == null ? null : TagDto.fromJson(tagJson),
    );
  }

  /// Null when the row is embedded under its meal and the column is omitted.
  final String? mealId;
  final int tagId;

  /// The related tag; null when the relation was not embedded or is not
  /// readable.
  final TagDto? tag;
}
