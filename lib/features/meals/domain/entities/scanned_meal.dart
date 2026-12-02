/// A meal recognized from a photo: an estimate to review, never a fact.
class ScannedMeal {
  const ScannedMeal({
    required this.name,
    required this.items,
    this.confidence = ScanConfidence.low,
    this.note = '',
  });

  final String name;
  final List<ScannedFood> items;
  final ScanConfidence confidence;

  /// What is uncertain, in the model's words (may be empty).
  final String note;
}

enum ScanConfidence { low, medium, high }

/// One recognized food with its estimated weight and the nutrition of that
/// weight.
class ScannedFood {
  const ScannedFood({
    required this.name,
    required this.grams,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
  });

  final String name;
  final double grams;
  final double calories;
  final double protein;
  final double carbs;
  final double fat;
}
