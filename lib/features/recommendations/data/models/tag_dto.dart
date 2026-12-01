import 'catalog_json.dart';

/// Row of the `tags` table.
class TagDto {
  const TagDto({required this.id, required this.name});

  factory TagDto.fromJson(Map<String, dynamic> json) => TagDto(
    id: CatalogJson.requireInt(json, 'id'),
    name: CatalogJson.requireString(json, 'name'),
  );

  final int id;
  final String name;
}
