import 'planned_meal.dart';

/// Daily macro and calorie totals for a meal plan.
class PlanNutrition {
  const PlanNutrition({
    required this.calories,
    required this.targetCalories,
    required this.proteinGrams,
    required this.targetProteinGrams,
    required this.carbsGrams,
    required this.targetCarbsGrams,
    required this.fatGrams,
    required this.targetFatGrams,
    String? note,
  }) : _note = note;

  final int calories;
  final int targetCalories;
  final int proteinGrams;
  final int targetProteinGrams;
  final int carbsGrams;
  final int targetCarbsGrams;
  final int fatGrams;
  final int targetFatGrams;
  final String? _note;

  /// Human-readable summary calculated dynamically against [targetCalories].
  String get note {
    final override = _note?.trim();
    if (override != null && override.isNotEmpty) return override;
    if (calories == 0) {
      return 'No meals planned yet. Target is $targetCalories kcal.';
    }
    final diff = targetCalories - calories;
    if (diff > 0) {
      return 'Estimates for planned portions, not consumed food. $diff kcal below your daily target.';
    }
    if (diff < 0) {
      return 'Estimates for planned portions, not consumed food. ${diff.abs()} kcal above your daily target.';
    }
    return 'Estimates for planned portions, matching your daily calorie target.';
  }

  factory PlanNutrition.fromMeals(
    List<PlannedMeal> meals, {
    required int targetCalories,
    required int targetProteinGrams,
    required int targetCarbsGrams,
    required int targetFatGrams,
    String? note,
  }) {
    var totalCal = 0;
    var totalP = 0;
    var totalC = 0;
    var totalF = 0;
    for (final meal in meals) {
      totalCal += meal.calories;
      totalP += meal.proteinGrams;
      totalC += meal.carbsGrams;
      totalF += meal.fatGrams;
    }
    return PlanNutrition(
      calories: totalCal,
      targetCalories: targetCalories,
      proteinGrams: totalP,
      targetProteinGrams: targetProteinGrams,
      carbsGrams: totalC,
      targetCarbsGrams: targetCarbsGrams,
      fatGrams: totalF,
      targetFatGrams: targetFatGrams,
      note: note,
    );
  }

  double get caloriesRatio =>
      targetCalories > 0 ? (calories / targetCalories).clamp(0.0, 1.0) : 0.0;
  double get proteinRatio => targetProteinGrams > 0
      ? (proteinGrams / targetProteinGrams).clamp(0.0, 1.0)
      : 0.0;
  double get carbsRatio => targetCarbsGrams > 0
      ? (carbsGrams / targetCarbsGrams).clamp(0.0, 1.0)
      : 0.0;
  double get fatRatio =>
      targetFatGrams > 0 ? (fatGrams / targetFatGrams).clamp(0.0, 1.0) : 0.0;

  Map<String, dynamic> toJson() => {
    'calories': calories,
    'targetCalories': targetCalories,
    'proteinGrams': proteinGrams,
    'targetProteinGrams': targetProteinGrams,
    'carbsGrams': carbsGrams,
    'targetCarbsGrams': targetCarbsGrams,
    'fatGrams': fatGrams,
    'targetFatGrams': targetFatGrams,
    'note': _note,
  };

  factory PlanNutrition.fromJson(Map<String, dynamic> json) {
    return PlanNutrition(
      calories: (json['calories'] as num?)?.toInt() ?? 0,
      targetCalories: (json['targetCalories'] as num?)?.toInt() ?? 2000,
      proteinGrams: (json['proteinGrams'] as num?)?.toInt() ?? 0,
      targetProteinGrams: (json['targetProteinGrams'] as num?)?.toInt() ?? 120,
      carbsGrams: (json['carbsGrams'] as num?)?.toInt() ?? 0,
      targetCarbsGrams: (json['targetCarbsGrams'] as num?)?.toInt() ?? 220,
      fatGrams: (json['fatGrams'] as num?)?.toInt() ?? 0,
      targetFatGrams: (json['targetFatGrams'] as num?)?.toInt() ?? 65,
      note: json['note'] as String?,
    );
  }
}
