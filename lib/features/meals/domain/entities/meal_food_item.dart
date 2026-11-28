/// Individual food item detected or logged in a meal.
class MealFoodItem {
  const MealFoodItem({
    required this.name,
    required this.amount,
    this.unit = 'g',
    this.warning = false,
    this.caloriesPer100g = 130,
    this.proteinPer100g = 10,
    this.carbsPer100g = 15,
    this.fatPer100g = 4,
    this.gramsPerServing = 100,
    this.gramsPerPiece = 50,
    this.allergens = const {},
  });

  final String name;
  final String amount;
  final String unit;
  final bool warning;
  final double caloriesPer100g;
  final double proteinPer100g;
  final double carbsPer100g;
  final double fatPer100g;
  final double gramsPerServing;
  final double gramsPerPiece;
  final Set<String> allergens;

  double get numericAmount {
    final cleaned = amount.replaceAll(RegExp(r'[^0-9.]'), '');
    return double.tryParse(cleaned) ?? 0;
  }

  double get effectiveGrams {
    final qty = numericAmount;
    if (qty <= 0) return 0;
    switch (unit.toLowerCase()) {
      case 'g':
      case 'ml':
        return qty;
      case 'serving':
      case 'bowl':
      case 'cup':
        return qty * gramsPerServing;
      case 'piece':
      case 'slice':
        return qty * gramsPerPiece;
      case 'tbsp':
        return qty * 15;
      case 'tsp':
        return qty * 5;
      default:
        return qty;
    }
  }

  int get calculatedCalories =>
      ((caloriesPer100g * effectiveGrams) / 100.0).round();

  double get calculatedProtein => (proteinPer100g * effectiveGrams) / 100.0;

  double get calculatedCarbs => (carbsPer100g * effectiveGrams) / 100.0;

  double get calculatedFat => (fatPer100g * effectiveGrams) / 100.0;

  MealFoodItem copyWith({
    String? name,
    String? amount,
    String? unit,
    bool? warning,
    double? caloriesPer100g,
    double? proteinPer100g,
    double? carbsPer100g,
    double? fatPer100g,
    double? gramsPerServing,
    double? gramsPerPiece,
    Set<String>? allergens,
  }) {
    return MealFoodItem(
      name: name ?? this.name,
      amount: amount ?? this.amount,
      unit: unit ?? this.unit,
      warning: warning ?? this.warning,
      caloriesPer100g: caloriesPer100g ?? this.caloriesPer100g,
      proteinPer100g: proteinPer100g ?? this.proteinPer100g,
      carbsPer100g: carbsPer100g ?? this.carbsPer100g,
      fatPer100g: fatPer100g ?? this.fatPer100g,
      gramsPerServing: gramsPerServing ?? this.gramsPerServing,
      gramsPerPiece: gramsPerPiece ?? this.gramsPerPiece,
      allergens: allergens ?? this.allergens,
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'amount': amount,
    'unit': unit,
    'warning': warning,
    'caloriesPer100g': caloriesPer100g,
    'proteinPer100g': proteinPer100g,
    'carbsPer100g': carbsPer100g,
    'fatPer100g': fatPer100g,
    'gramsPerServing': gramsPerServing,
    'gramsPerPiece': gramsPerPiece,
    'allergens': allergens.toList(growable: false),
  };

  factory MealFoodItem.fromJson(Map<String, dynamic> json) {
    return MealFoodItem(
      name: json['name'] as String? ?? '',
      amount: json['amount'] as String? ?? '0',
      unit: json['unit'] as String? ?? 'g',
      warning: json['warning'] as bool? ?? false,
      caloriesPer100g: (json['caloriesPer100g'] as num?)?.toDouble() ?? 130,
      proteinPer100g: (json['proteinPer100g'] as num?)?.toDouble() ?? 10,
      carbsPer100g: (json['carbsPer100g'] as num?)?.toDouble() ?? 15,
      fatPer100g: (json['fatPer100g'] as num?)?.toDouble() ?? 4,
      gramsPerServing: (json['gramsPerServing'] as num?)?.toDouble() ?? 100,
      gramsPerPiece: (json['gramsPerPiece'] as num?)?.toDouble() ?? 50,
      allergens:
          (json['allergens'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toSet() ??
          const {},
    );
  }
}
