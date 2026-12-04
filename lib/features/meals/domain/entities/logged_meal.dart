import 'meal_food_item.dart';
import 'meal_nutrition.dart';

/// Business entity representing a logged or detected meal in NutriVision.
class LoggedMeal {
  const LoggedMeal({
    required this.id,
    required this.name,
    required this.category,
    required this.timeLabel,
    required this.servingLabel,
    required this.imageUrl,
    required this.nutrition,
    required this.foods,
    this.isEaten = true,
    this.loggedAt,
    this.recipeId,
    this.plannedMealId,
  });

  final String id;
  final String name;
  final String category;
  final String timeLabel;
  final String servingLabel;
  final String imageUrl;
  final MealNutrition nutrition;
  final List<MealFoodItem> foods;
  final bool isEaten;
  final DateTime? loggedAt;
  final String? recipeId;
  final String? plannedMealId;

  DateTime get effectiveLoggedAt => loggedAt ?? DateTime.now();

  /// Local calendar day key formatted as `yyyy-MM-dd`.
  String get dateKey {
    final dt = effectiveLoggedAt;
    final month = dt.month.toString().padLeft(2, '0');
    final day = dt.day.toString().padLeft(2, '0');
    return '${dt.year}-$month-$day';
  }

  LoggedMeal copyWith({
    String? id,
    String? name,
    String? category,
    String? timeLabel,
    String? servingLabel,
    String? imageUrl,
    MealNutrition? nutrition,
    List<MealFoodItem>? foods,
    bool? isEaten,
    DateTime? loggedAt,
    String? recipeId,
    String? plannedMealId,
  }) {
    return LoggedMeal(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      timeLabel: timeLabel ?? this.timeLabel,
      servingLabel: servingLabel ?? this.servingLabel,
      imageUrl: imageUrl ?? this.imageUrl,
      nutrition: nutrition ?? this.nutrition,
      foods: foods ?? this.foods,
      isEaten: isEaten ?? this.isEaten,
      loggedAt: loggedAt ?? this.loggedAt,
      recipeId: recipeId ?? this.recipeId,
      plannedMealId: plannedMealId ?? this.plannedMealId,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'category': category,
    'timeLabel': timeLabel,
    'servingLabel': servingLabel,
    'imageUrl': imageUrl,
    'nutrition': nutrition.toJson(),
    'foods': foods.map((f) => f.toJson()).toList(growable: false),
    'isEaten': isEaten,
    'loggedAt': effectiveLoggedAt.toIso8601String(),
    'recipeId': recipeId,
    'plannedMealId': plannedMealId,
  };

  factory LoggedMeal.fromJson(Map<String, dynamic> json) {
    final nutritionMap = json['nutrition'];
    final foodsList = json['foods'] as List<dynamic>? ?? const [];
    final loggedAtRaw = json['loggedAt'] as String?;
    return LoggedMeal(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Meal',
      category: json['category'] as String? ?? 'Lunch',
      timeLabel: json['timeLabel'] as String? ?? '',
      servingLabel: json['servingLabel'] as String? ?? '1 serving',
      imageUrl: json['imageUrl'] as String? ?? '',
      nutrition: nutritionMap is Map<String, dynamic>
          ? MealNutrition.fromJson(nutritionMap)
          : const MealNutrition(
              calories: 0,
              protein: '0 g',
              carbs: '0 g',
              fat: '0 g',
            ),
      foods: foodsList
          .whereType<Map<String, dynamic>>()
          .map(MealFoodItem.fromJson)
          .toList(growable: false),
      isEaten: json['isEaten'] as bool? ?? true,
      loggedAt: loggedAtRaw != null ? DateTime.tryParse(loggedAtRaw) : null,
      recipeId: json['recipeId'] as String?,
      plannedMealId: json['plannedMealId'] as String?,
    );
  }
}
