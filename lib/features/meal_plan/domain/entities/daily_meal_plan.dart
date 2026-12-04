import 'plan_nutrition.dart';
import 'planned_meal.dart';

/// Full plan for a given day.
class DailyMealPlan {
  const DailyMealPlan({
    required this.date,
    required this.formattedDate,
    required this.isToday,
    required this.nutrition,
    required this.meals,
    this.statusNote = '',
  });

  final DateTime date;
  final String formattedDate;
  final bool isToday;
  final PlanNutrition nutrition;
  final List<PlannedMeal> meals;
  final String statusNote;

  String get effectiveStatusNote {
    if (statusNote.trim().isNotEmpty) return statusNote;
    final loggedCount = meals.where((m) => m.isLogged).length;
    if (meals.isEmpty) return 'No planned meals';
    if (loggedCount == 0) return '${meals.length} planned meals · Not logged';
    return '${meals.length} planned meals · $loggedCount logged';
  }

  DailyMealPlan copyWith({
    DateTime? date,
    String? formattedDate,
    bool? isToday,
    PlanNutrition? nutrition,
    List<PlannedMeal>? meals,
    String? statusNote,
  }) {
    return DailyMealPlan(
      date: date ?? this.date,
      formattedDate: formattedDate ?? this.formattedDate,
      isToday: isToday ?? this.isToday,
      nutrition: nutrition ?? this.nutrition,
      meals: meals ?? this.meals,
      statusNote: statusNote ?? this.statusNote,
    );
  }

  Map<String, dynamic> toJson() => {
    'date': DateTime(date.year, date.month, date.day).toIso8601String(),
    'formattedDate': formattedDate,
    'isToday': isToday,
    'nutrition': nutrition.toJson(),
    'meals': meals.map((m) => m.toJson()).toList(growable: false),
    'statusNote': statusNote,
  };

  factory DailyMealPlan.fromJson(Map<String, dynamic> json) {
    final parsedDate =
        DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now();
    final now = DateTime.now();
    final isTodayFlag =
        parsedDate.year == now.year &&
        parsedDate.month == now.month &&
        parsedDate.day == now.day;
    final rawMeals = json['meals'] as List<dynamic>? ?? const [];
    final rawNutrition = json['nutrition'];
    return DailyMealPlan(
      date: parsedDate,
      formattedDate: json['formattedDate'] as String? ?? '',
      isToday: isTodayFlag,
      nutrition: rawNutrition is Map<String, dynamic>
          ? PlanNutrition.fromJson(rawNutrition)
          : const PlanNutrition(
              calories: 0,
              targetCalories: 2000,
              proteinGrams: 0,
              targetProteinGrams: 120,
              carbsGrams: 0,
              targetCarbsGrams: 220,
              fatGrams: 0,
              targetFatGrams: 65,
            ),
      meals: rawMeals
          .whereType<Map<String, dynamic>>()
          .map(PlannedMeal.fromJson)
          .toList(growable: false),
      statusNote: json['statusNote'] as String? ?? '',
    );
  }
}
