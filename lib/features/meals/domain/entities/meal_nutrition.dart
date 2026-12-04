import 'meal_food_item.dart';

/// Nutrition macro values for a meal.
class MealNutrition {
  const MealNutrition({
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
  });

  final int calories;
  final String protein;
  final String carbs;
  final String fat;

  int get proteinGrams => _parseGrams(protein);
  int get carbsGrams => _parseGrams(carbs);
  int get fatGrams => _parseGrams(fat);

  static int _parseGrams(String value) {
    final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
    return int.tryParse(digits) ?? 0;
  }

  factory MealNutrition.fromTotals({
    required int calories,
    required int proteinGrams,
    required int carbsGrams,
    required int fatGrams,
  }) {
    return MealNutrition(
      calories: calories < 0 ? 0 : calories,
      protein: '${proteinGrams < 0 ? 0 : proteinGrams} g',
      carbs: '${carbsGrams < 0 ? 0 : carbsGrams} g',
      fat: '${fatGrams < 0 ? 0 : fatGrams} g',
    );
  }

  factory MealNutrition.fromItems(List<MealFoodItem> items) {
    var totalCal = 0;
    var totalProtein = 0.0;
    var totalCarbs = 0.0;
    var totalFat = 0.0;

    for (final item in items) {
      totalCal += item.calculatedCalories;
      totalProtein += item.calculatedProtein;
      totalCarbs += item.calculatedCarbs;
      totalFat += item.calculatedFat;
    }

    return MealNutrition.fromTotals(
      calories: totalCal,
      proteinGrams: totalProtein.round(),
      carbsGrams: totalCarbs.round(),
      fatGrams: totalFat.round(),
    );
  }

  MealNutrition copyWith({
    int? calories,
    String? protein,
    String? carbs,
    String? fat,
  }) {
    return MealNutrition(
      calories: calories ?? this.calories,
      protein: protein ?? this.protein,
      carbs: carbs ?? this.carbs,
      fat: fat ?? this.fat,
    );
  }

  Map<String, dynamic> toJson() => {
    'calories': calories,
    'protein': protein,
    'carbs': carbs,
    'fat': fat,
  };

  factory MealNutrition.fromJson(Map<String, dynamic> json) {
    return MealNutrition(
      calories: (json['calories'] as num?)?.toInt() ?? 0,
      protein: json['protein'] as String? ?? '0 g',
      carbs: json['carbs'] as String? ?? '0 g',
      fat: json['fat'] as String? ?? '0 g',
    );
  }
}
