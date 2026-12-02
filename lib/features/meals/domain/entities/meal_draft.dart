import 'dart:typed_data';

import 'logged_meal.dart';
import 'meal_food_item.dart';
import 'meal_nutrition.dart';

/// Mutable workflow draft for reviewing/editing a scanned or manual meal
/// before confirming it into the user's diary.
class MealDraft {
  const MealDraft({
    this.editingMealId,
    required this.name,
    required this.category,
    required this.loggedAt,
    required this.imageUrl,
    required this.foods,
    this.source = 'manual',
    this.recipeId,
    this.plannedMealId,
    this.photoBytes,
    this.scanNote,
  });

  final String? editingMealId;
  final String name;
  final String category;
  final DateTime loggedAt;
  final String imageUrl;
  final List<MealFoodItem> foods;
  final String source;
  final String? recipeId;
  final String? plannedMealId;

  /// The scanned photo, shown while reviewing; never saved with the meal.
  final Uint8List? photoBytes;

  /// How sure the AI estimate is and what is uncertain (scan drafts only).
  final String? scanNote;

  bool get isEditing => editingMealId != null;

  MealNutrition get nutrition => MealNutrition.fromItems(foods);

  List<MealFoodItem> get warningItems =>
      foods.where((f) => f.warning).toList(growable: false);

  String formatTimeLabel() {
    final now = DateTime.now();
    final isToday =
        loggedAt.year == now.year &&
        loggedAt.month == now.month &&
        loggedAt.day == now.day;
    final hour12 = loggedAt.hour % 12 == 0 ? 12 : loggedAt.hour % 12;
    final minute = loggedAt.minute.toString().padLeft(2, '0');
    final period = loggedAt.hour >= 12 ? 'PM' : 'AM';
    final dayPrefix = isToday ? 'Today' : '${loggedAt.month}/${loggedAt.day}';
    return '$dayPrefix · $hour12:$minute $period';
  }

  String formatClockOnly() {
    final hour12 = loggedAt.hour % 12 == 0 ? 12 : loggedAt.hour % 12;
    final minute = loggedAt.minute.toString().padLeft(2, '0');
    final period = loggedAt.hour >= 12 ? 'PM' : 'AM';
    return '$hour12:$minute $period';
  }

  static String inferCategoryForTime(DateTime time) {
    final hour = time.hour;
    if (hour >= 5 && hour < 11) return 'Breakfast';
    if (hour >= 11 && hour < 16) return 'Lunch';
    if (hour >= 16 && hour < 22) return 'Dinner';
    return 'Snack';
  }

  LoggedMeal toLoggedMeal({required String id}) {
    final itemWord = foods.length == 1 ? 'item' : 'items';
    return LoggedMeal(
      id: editingMealId ?? id,
      name: name.trim().isEmpty ? 'Logged meal' : name.trim(),
      category: category,
      timeLabel: formatTimeLabel(),
      servingLabel:
          '${foods.length} $itemWord · Logged at ${formatClockOnly()}',
      imageUrl: imageUrl,
      nutrition: nutrition,
      foods: List<MealFoodItem>.unmodifiable(foods),
      isEaten: true,
      loggedAt: loggedAt,
      recipeId: recipeId,
      plannedMealId: plannedMealId,
    );
  }

  MealDraft copyWith({
    String? editingMealId,
    String? name,
    String? category,
    DateTime? loggedAt,
    String? imageUrl,
    List<MealFoodItem>? foods,
    String? source,
    String? recipeId,
    String? plannedMealId,
    Uint8List? photoBytes,
    String? scanNote,
  }) {
    return MealDraft(
      editingMealId: editingMealId ?? this.editingMealId,
      name: name ?? this.name,
      category: category ?? this.category,
      loggedAt: loggedAt ?? this.loggedAt,
      imageUrl: imageUrl ?? this.imageUrl,
      foods: foods ?? this.foods,
      source: source ?? this.source,
      recipeId: recipeId ?? this.recipeId,
      plannedMealId: plannedMealId ?? this.plannedMealId,
      photoBytes: photoBytes ?? this.photoBytes,
      scanNote: scanNote ?? this.scanNote,
    );
  }
}
