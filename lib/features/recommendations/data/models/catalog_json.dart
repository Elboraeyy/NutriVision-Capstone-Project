/// Defensive readers for Supabase/PostgREST JSON rows.
///
/// PostgREST returns Postgres `numeric` as a JSON number or, for some
/// precisions, as a string. These helpers accept both, treat blanks as null,
/// and throw a [FormatException] only for required fields.
abstract final class CatalogJson {
  /// Required non-empty text; also accepts integers (for `bigint` ids).
  static String requireString(Map<String, dynamic> json, String key) {
    final value = optionalString(json, key);
    if (value == null) {
      throw FormatException('Missing required field "$key".');
    }
    return value;
  }

  /// Trimmed text, or null when absent or blank.
  static String? optionalString(Map<String, dynamic> json, String key) {
    final raw = json[key];
    if (raw == null) return null;
    if (raw is String) {
      final trimmed = raw.trim();
      return trimmed.isEmpty ? null : trimmed;
    }
    if (raw is num || raw is bool) return raw.toString();
    throw FormatException('Field "$key" is not text.');
  }

  /// Numeric value as double, or null when absent, blank, or unparsable.
  static double? optionalDouble(Map<String, dynamic> json, String key) {
    final raw = json[key];
    if (raw is num) return raw.isFinite ? raw.toDouble() : null;
    if (raw is String) {
      final parsed = double.tryParse(raw.trim());
      return parsed != null && parsed.isFinite ? parsed : null;
    }
    return null;
  }

  /// Integer value, or null when absent, blank, or unparsable. Whole-number
  /// doubles such as `2.0` are accepted.
  static int? optionalInt(Map<String, dynamic> json, String key) {
    final value = optionalDouble(json, key);
    if (value == null || value != value.truncateToDouble()) return null;
    return value.toInt();
  }

  /// Required integer.
  static int requireInt(Map<String, dynamic> json, String key) {
    final value = optionalInt(json, key);
    if (value == null) {
      throw FormatException('Missing or invalid integer field "$key".');
    }
    return value;
  }

  /// Boolean value, or null when absent or not a boolean.
  static bool? optionalBool(Map<String, dynamic> json, String key) {
    final raw = json[key];
    if (raw is bool) return raw;
    if (raw is String) {
      final lower = raw.trim().toLowerCase();
      if (lower == 'true') return true;
      if (lower == 'false') return false;
    }
    return null;
  }

  /// Embedded one-to-many rows (`ingredients(...)`); absent means empty.
  static List<Map<String, dynamic>> rows(
    Map<String, dynamic> json,
    String key,
  ) {
    final raw = json[key];
    if (raw == null) return const [];
    if (raw is! List) {
      throw FormatException('Field "$key" is not a list.');
    }
    return raw.whereType<Map>().map(Map<String, dynamic>.from).toList();
  }

  /// Embedded many-to-one row (`tags(...)`); absent means null.
  static Map<String, dynamic>? row(Map<String, dynamic> json, String key) {
    final raw = json[key];
    if (raw is Map) return Map<String, dynamic>.from(raw);
    return null;
  }
}
