import 'planned_recipe_details.dart';

/// Single planned meal inside a daily meal schedule.
class PlannedMeal {
  const PlannedMeal({
    required this.id,
    required this.type,
    required this.time,
    required this.title,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.imageUrl,
    required this.allergens,
    required this.tileColorHex,
    this.recipeId,
    this.isLogged = false,
    this.servings = 1,
    this.aiRecipe,
  });

  final String id;
  final String type;
  final String time;
  final String title;
  final int calories;
  final String protein;
  final String carbs;
  final String fat;
  final String imageUrl;
  final String allergens;
  final int tileColorHex;
  final String? recipeId;
  final bool isLogged;

  /// Portion of the recipe (0.5 to 2); calories and macros already include
  /// it.
  final double servings;

  /// The recipe, when the AI wrote this meal for a generated plan; null for
  /// catalog meals (owner request, 2026-12-04).
  final PlannedRecipeDetails? aiRecipe;

  bool get isAiGenerated => aiRecipe != null;

  /// "½ serving", "1 serving", "1.5 servings", "2 servings".
  String get servingsLabel {
    if (servings == .5) return '½ serving';
    final amount = servings == servings.roundToDouble()
        ? servings.toInt().toString()
        : servings.toString();
    return '$amount ${servings == 1 ? 'serving' : 'servings'}';
  }

  int get proteinGrams => _parseGrams(protein);
  int get carbsGrams => _parseGrams(carbs);
  int get fatGrams => _parseGrams(fat);

  static int _parseGrams(String value) {
    final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
    return int.tryParse(digits) ?? 0;
  }

  PlannedMeal copyWith({
    String? id,
    String? type,
    String? time,
    String? title,
    int? calories,
    String? protein,
    String? carbs,
    String? fat,
    String? imageUrl,
    String? allergens,
    int? tileColorHex,
    String? recipeId,
    bool? isLogged,
    double? servings,
    PlannedRecipeDetails? aiRecipe,
  }) {
    return PlannedMeal(
      id: id ?? this.id,
      type: type ?? this.type,
      time: time ?? this.time,
      title: title ?? this.title,
      calories: calories ?? this.calories,
      protein: protein ?? this.protein,
      carbs: carbs ?? this.carbs,
      fat: fat ?? this.fat,
      imageUrl: imageUrl ?? this.imageUrl,
      allergens: allergens ?? this.allergens,
      tileColorHex: tileColorHex ?? this.tileColorHex,
      recipeId: recipeId ?? this.recipeId,
      isLogged: isLogged ?? this.isLogged,
      servings: servings ?? this.servings,
      aiRecipe: aiRecipe ?? this.aiRecipe,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type,
    'time': time,
    'title': title,
    'calories': calories,
    'protein': protein,
    'carbs': carbs,
    'fat': fat,
    'imageUrl': imageUrl,
    'allergens': allergens,
    'tileColorHex': tileColorHex,
    'recipeId': recipeId,
    'isLogged': isLogged,
    // Plans saved before portions had none: one serving.
    if (servings != 1) 'servings': servings,
    if (aiRecipe != null) 'aiRecipe': aiRecipe!.toJson(),
  };

  factory PlannedMeal.fromJson(Map<String, dynamic> json) {
    return PlannedMeal(
      id: json['id'] as String? ?? '',
      type: json['type'] as String? ?? 'Meal',
      time: json['time'] as String? ?? '12:30 PM',
      title: json['title'] as String? ?? 'Planned meal',
      calories: (json['calories'] as num?)?.toInt() ?? 0,
      protein: json['protein'] as String? ?? '0g',
      carbs: json['carbs'] as String? ?? '0g',
      fat: json['fat'] as String? ?? '0g',
      imageUrl: json['imageUrl'] as String? ?? '',
      allergens: json['allergens'] as String? ?? 'None',
      tileColorHex: (json['tileColorHex'] as num?)?.toInt() ?? 0xFFE9F0CE,
      recipeId: json['recipeId'] as String?,
      isLogged: json['isLogged'] as bool? ?? false,
      servings: (json['servings'] as num?)?.toDouble() ?? 1,
      aiRecipe: PlannedRecipeDetails.fromJson(json['aiRecipe']),
    );
  }
}
