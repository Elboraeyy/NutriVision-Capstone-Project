import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/food_estimate_exception.dart';
import '../../domain/entities/food_nutrition_item.dart';
import '../../domain/usecases/estimate_food_nutrition.dart';

/// How a typed food name check ended.
enum FoodCheckOutcome {
  /// The AI recognized the food and corrected its name.
  checked,

  /// The AI says the name is not a food or drink.
  notFood,

  /// The AI service cannot answer now.
  unavailable,

  /// The AI usage limit is reached for now.
  quota,

  /// There is no AI service (tests, or not configured).
  notChecked,
}

/// The result of [FoodCheckCubit.check].
class FoodCheckResult {
  const FoodCheckResult(this.outcome, {required this.name, this.food});

  final FoodCheckOutcome outcome;

  /// The name to use: corrected by the AI when [outcome] is
  /// [FoodCheckOutcome.checked], otherwise the typed name.
  final String name;

  /// The AI's nutrition per 100 g, when checked.
  final FoodNutritionItem? food;

  /// False only when the AI says the name is not a food.
  bool get isFood => outcome != FoodCheckOutcome.notFood;

  /// The AI was needed but could not answer.
  bool get couldNotCheck =>
      outcome == FoodCheckOutcome.unavailable ||
      outcome == FoodCheckOutcome.quota;

  /// Why the name was refused, for [FoodCheckOutcome.notFood].
  String get notFoodMessage =>
      '“$name” doesn’t look like a food. Check the name.';

  /// For a name kept as typed because the AI could not answer.
  String get addedAsTypedMessage => outcome == FoodCheckOutcome.quota
      ? 'The AI usage limit is reached for now, so “$name” was '
            'added as you typed it.'
      : 'Couldn’t check “$name” right now, so it was added '
            'as you typed it.';
}

/// Checks a food name the user typed (a custom favorite food or a custom
/// food) with the AI service: only the name is sent. The state is true while
/// a check runs.
///
/// Never use it for allergies or other health data.
class FoodCheckCubit extends Cubit<bool> {
  FoodCheckCubit({EstimateFoodNutrition? estimateFoodNutrition})
    : _estimate = estimateFoodNutrition,
      super(false);

  final EstimateFoodNutrition? _estimate;

  /// The cubit above [context], or null where none is provided (tests).
  static FoodCheckCubit? maybeOf(BuildContext context) {
    try {
      return BlocProvider.of<FoodCheckCubit>(context);
    } catch (_) {
      return null;
    }
  }

  /// Whether an AI service is configured.
  bool get canCheck => _estimate != null;

  Future<FoodCheckResult> check(String name) async {
    final typed = name.trim().replaceAll(RegExp(r'\s+'), ' ');
    final estimate = _estimate;
    if (estimate == null || typed.isEmpty) {
      return FoodCheckResult(FoodCheckOutcome.notChecked, name: typed);
    }
    emit(true);
    try {
      final food = await estimate(typed);
      if (food == null) {
        return FoodCheckResult(FoodCheckOutcome.notFood, name: typed);
      }
      return FoodCheckResult(
        FoodCheckOutcome.checked,
        name: food.name,
        food: food,
      );
    } on FoodEstimateException catch (error) {
      return FoodCheckResult(
        error.failure == FoodEstimateFailure.quota
            ? FoodCheckOutcome.quota
            : FoodCheckOutcome.unavailable,
        name: typed,
      );
    } finally {
      if (!isClosed) emit(false);
    }
  }
}
