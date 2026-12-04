import 'dart:async';

import '../../../../core/utils/allergens.dart';
import '../../domain/entities/food_estimate_exception.dart';
import '../../domain/entities/food_nutrition_item.dart';
import '../../domain/repositories/food_estimate_repository.dart';
import '../datasources/food_estimate_remote_data_source.dart';

/// [FoodEstimateRepository] that asks the AI service through [remote]. Without
/// a remote (tests, or no AI service) it cannot check and says so.
///
/// Answers are checked again here (the proxy checks them too) and kept in
/// memory for this session, so the same name is asked once.
class AiFoodEstimateRepository implements FoodEstimateRepository {
  AiFoodEstimateRepository({
    FoodEstimateRemoteDataSource? remote,
    this.timeout = const Duration(seconds: 20),
  }) : _remote = remote;

  final FoodEstimateRemoteDataSource? _remote;

  /// Longest wait overall; the proxy has its own shorter limit.
  final Duration timeout;

  /// Checked answers by lower-case name (null: not a food).
  final _answers = <String, FoodNutritionItem?>{};

  @override
  Future<FoodNutritionItem?> estimate(String name) async {
    final remote = _remote;
    if (remote == null) {
      throw const FoodEstimateException(FoodEstimateFailure.unavailable);
    }
    final cleaned = name.trim().replaceAll(RegExp(r'\s+'), ' ');
    final key = cleaned.toLowerCase();
    if (key.isEmpty) return null;
    if (_answers.containsKey(key)) return _answers[key];

    final Map<String, dynamic>? json;
    try {
      json = await remote.estimate(cleaned).timeout(timeout);
    } on FoodEstimateException {
      rethrow;
    } on Object {
      throw const FoodEstimateException(FoodEstimateFailure.unavailable);
    }
    final food = json == null ? null : _fromJson(json, key);
    if (json != null && food == null) {
      throw const FoodEstimateException(FoodEstimateFailure.unavailable);
    }
    _answers[key] = food;
    return food;
  }

  static FoodNutritionItem? _fromJson(Map<String, dynamic> json, String key) {
    final rawName = json['name'];
    final name = rawName is String ? rawName.trim() : '';
    final calories = _inRange(json['caloriesPer100g'], 900);
    final protein = _inRange(json['proteinPer100g'], 100);
    final carbs = _inRange(json['carbsPer100g'], 100);
    final fat = _inRange(json['fatPer100g'], 100);
    if (name.isEmpty ||
        name.length > 80 ||
        calories == null ||
        protein == null ||
        carbs == null ||
        fat == null ||
        // 100 g of food cannot hold more than 100 g of macros.
        protein + carbs + fat > 102) {
      return null;
    }
    return FoodNutritionItem(
      id: 'ai:$key',
      name: name,
      category: 'Estimated',
      caloriesPer100g: calories,
      proteinPer100g: protein,
      carbsPer100g: carbs,
      fatPer100g: fat,
      allergens: Allergens.detect([name, key]),
    );
  }

  static double? _inRange(Object? value, double max) {
    if (value is! num) return null;
    final number = value.toDouble();
    return number.isFinite && number >= 0 && number <= max ? number : null;
  }
}
