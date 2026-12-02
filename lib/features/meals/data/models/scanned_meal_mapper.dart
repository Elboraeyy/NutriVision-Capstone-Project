import '../../domain/entities/scanned_meal.dart';

/// Turns the AI service's `scan` JSON into a [ScannedMeal], checking every
/// value again on the device: the answer is an estimate and may be wrong or
/// malformed.
abstract final class ScannedMealMapper {
  static const maxItems = 12;
  static const maxGrams = 2000.0;
  static const maxCalories = 3000.0;
  static const maxMacro = 400.0;

  /// Null when no usable food is in [json].
  static ScannedMeal? fromJson(Map<String, dynamic> json) {
    final raw = json['items'];
    if (raw is! List) return null;
    final items = <ScannedFood>[];
    for (final entry in raw.take(maxItems)) {
      if (entry is! Map) continue;
      final food = _food(Map<String, dynamic>.from(entry));
      if (food != null) items.add(food);
    }
    if (items.isEmpty) return null;

    final name = _text(json['name'], 100) ?? items.first.name;
    final confidence = switch (json['confidence']) {
      'high' => ScanConfidence.high,
      'medium' => ScanConfidence.medium,
      _ => ScanConfidence.low,
    };
    return ScannedMeal(
      name: name,
      items: List.unmodifiable(items),
      confidence: confidence,
      note: _text(json['note'], 200) ?? '',
    );
  }

  static ScannedFood? _food(Map<String, dynamic> json) {
    final name = _text(json['name'], 80);
    final grams = _number(json['grams'], 1, maxGrams);
    final protein = _number(json['protein'], 0, maxMacro);
    final carbs = _number(json['carbs'], 0, maxMacro);
    final fat = _number(json['fat'], 0, maxMacro);
    var calories = _number(json['calories'], 0, maxCalories);
    if (name == null ||
        grams == null ||
        protein == null ||
        carbs == null ||
        fat == null ||
        calories == null) {
      return null;
    }
    // Calories that disagree with the macros by more than a third are
    // replaced by the energy the macros give (4/4/9 kcal per gram).
    final fromMacros = 4 * protein + 4 * carbs + 9 * fat;
    if (fromMacros > 0 &&
        (calories == 0 || (calories - fromMacros).abs() / fromMacros > 0.35)) {
      calories = fromMacros.clamp(0, maxCalories).toDouble();
    }
    return ScannedFood(
      name: name,
      grams: grams,
      calories: calories,
      protein: protein,
      carbs: carbs,
      fat: fat,
    );
  }

  static String? _text(Object? value, int max) {
    if (value is! String) return null;
    final cleaned = value
        .replaceAll(RegExp(r'https?://\S+'), '')
        .replaceAll(RegExp(r'[\u0000-\u001f]'), ' ')
        .trim();
    if (cleaned.isEmpty) return null;
    return cleaned.length > max ? cleaned.substring(0, max) : cleaned;
  }

  static double? _number(Object? value, double min, double max) {
    if (value is! num) return null;
    final n = value.toDouble();
    return n.isFinite && n >= min && n <= max ? n : null;
  }
}
