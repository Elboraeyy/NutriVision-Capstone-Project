/// Pure domain model for a food item's reference nutrition per 100 g / ml.
class FoodNutritionItem {
  const FoodNutritionItem({
    required this.id,
    required this.name,
    required this.category,
    required this.caloriesPer100g,
    required this.proteinPer100g,
    required this.carbsPer100g,
    required this.fatPer100g,
    this.defaultAmount = 100,
    this.defaultUnit = 'g',
    this.gramsPerServing = 100,
    this.gramsPerPiece = 50,
    this.allergens = const {},
    this.dietaryTags = const {},
  });

  final String id;
  final String name;
  final String category;
  final double caloriesPer100g;
  final double proteinPer100g;
  final double carbsPer100g;
  final double fatPer100g;
  final double defaultAmount;
  final String defaultUnit;
  final double gramsPerServing;
  final double gramsPerPiece;
  final Set<String> allergens;
  final Set<String> dietaryTags;

  /// Converts a quantity in [unit] to grams/ml equivalent.
  double toGrams(double amount, String unit) {
    if (amount <= 0) return 0;
    switch (unit.toLowerCase()) {
      case 'g':
      case 'ml':
        return amount;
      case 'serving':
      case 'bowl':
      case 'cup':
        return amount * gramsPerServing;
      case 'piece':
      case 'slice':
      case 'tbsp':
        return amount * (unit.toLowerCase() == 'tbsp' ? 15 : gramsPerPiece);
      case 'tsp':
        return amount * 5;
      default:
        return amount;
    }
  }

  ({int calories, double protein, double carbs, double fat}) calculateFor(
    double amount,
    String unit,
  ) {
    final grams = toGrams(amount, unit);
    final factor = grams / 100.0;
    return (
      calories: (caloriesPer100g * factor).round(),
      protein: proteinPer100g * factor,
      carbs: carbsPer100g * factor,
      fat: fatPer100g * factor,
    );
  }
}
