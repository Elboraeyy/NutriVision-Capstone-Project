import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/utils/display_name.dart';

import '../../../../core/utils/allergens.dart';
import '../../../nutrition/domain/entities/food_estimate_exception.dart';
import '../../../nutrition/domain/entities/food_nutrition_item.dart';
import '../../../nutrition/domain/usecases/estimate_food_nutrition.dart';
import '../../../nutrition/domain/usecases/find_best_food_match.dart';
import '../../domain/entities/logged_meal.dart';
import '../../domain/entities/meal_draft.dart';
import '../../domain/entities/meal_food_item.dart';
import '../../domain/entities/meal_nutrition.dart';
import '../../domain/entities/scanned_meal.dart';
import '../../domain/repositories/meals_repository.dart';
import '../../domain/usecases/delete_meal.dart';
import '../../domain/usecases/get_recent_meals.dart';
import '../../domain/usecases/save_meal.dart';
import '../../domain/services/meal_slot_resolver.dart';

enum MealsStatus { initial, loading, success, failure }

sealed class MealsEvent {
  const MealsEvent();
}

final class MealsStarted extends MealsEvent {
  const MealsStarted();
}

final class MealSelected extends MealsEvent {
  const MealSelected(this.mealId);
  final String mealId;
}

/// A photo was analyzed: start a draft from the estimated meal for the user
/// to review and correct (nothing is saved yet).
final class MealScanResultReady extends MealsEvent {
  const MealScanResultReady(this.scanned, {this.photoBytes});
  final ScannedMeal scanned;

  /// The photo, kept in memory for the review screen only.
  final Uint8List? photoBytes;
}

final class MealManualDraftStarted extends MealsEvent {
  const MealManualDraftStarted({this.category, this.loggedAt});
  final String? category;
  final DateTime? loggedAt;
}

final class MealEditDraftStarted extends MealsEvent {
  const MealEditDraftStarted(this.meal);
  final LoggedMeal meal;
}

final class MealDraftMetadataUpdated extends MealsEvent {
  const MealDraftMetadataUpdated({this.name, this.category, this.loggedAt});
  final String? name;
  final String? category;
  final DateTime? loggedAt;
}

final class MealDraftFoodAdded extends MealsEvent {
  const MealDraftFoodAdded(this.item);
  final MealFoodItem item;
}

final class MealDraftFoodUpdated extends MealsEvent {
  const MealDraftFoodUpdated({
    required this.index,
    this.name,
    this.amount,
    this.unit,
    this.warning,
  });

  final int index;
  final String? name;
  final String? amount;
  final String? unit;
  final bool? warning;
}

final class MealDraftFoodRemoved extends MealsEvent {
  const MealDraftFoodRemoved(this.index);
  final int index;
}

final class MealDraftCleared extends MealsEvent {
  const MealDraftCleared();
}

final class MealDraftConfirmed extends MealsEvent {
  const MealDraftConfirmed();
}

final class MealSaveRequested extends MealsEvent {
  const MealSaveRequested(this.meal);
  final LoggedMeal meal;
}

/// Logs [meal] again as a new diary entry at [category] and [loggedAt]
/// ("Eaten before" in Add food). The original entry is kept.
final class MealLogAgainRequested extends MealsEvent {
  const MealLogAgainRequested(
    this.meal, {
    required this.category,
    required this.loggedAt,
  });
  final LoggedMeal meal;
  final String category;
  final DateTime loggedAt;
}

final class MealDeleteRequested extends MealsEvent {
  const MealDeleteRequested(this.id);
  final String id;
}

final class MealDeleteUndoRequested extends MealsEvent {
  const MealDeleteUndoRequested();
}

final class _MealsExternalReloadRequested extends MealsEvent {
  const _MealsExternalReloadRequested();
}

class MealsState {
  const MealsState({
    this.status = MealsStatus.initial,
    this.meals = const [],
    this.selectedMeal,
    this.draft,
    this.lastSavedMeal,
    this.lastDeletedMeal,
    this.saveCounter = 0,
    this.deleteCounter = 0,
    this.message,
    this.checkingFood = false,
    this.notice,
    this.noticeCounter = 0,
  });

  final MealsStatus status;
  final List<LoggedMeal> meals;
  final LoggedMeal? selectedMeal;
  final MealDraft? draft;
  final LoggedMeal? lastSavedMeal;
  final LoggedMeal? lastDeletedMeal;
  final int saveCounter;
  final int deleteCounter;
  final String? message;

  /// A typed food name is being checked with the AI service.
  final bool checkingFood;

  /// Short feedback about the last typed food check (not a failure); shown
  /// once each time [noticeCounter] grows.
  final String? notice;
  final int noticeCounter;

  List<LoggedMeal> get todayMeals {
    final now = DateTime.now();
    return meals
        .where((meal) {
          final dt = meal.effectiveLoggedAt;
          return dt.year == now.year &&
              dt.month == now.month &&
              dt.day == now.day;
        })
        .toList(growable: false);
  }

  MealsState copyWith({
    MealsStatus? status,
    List<LoggedMeal>? meals,
    LoggedMeal? selectedMeal,
    bool clearSelectedMeal = false,
    MealDraft? draft,
    bool clearDraft = false,
    LoggedMeal? lastSavedMeal,
    LoggedMeal? lastDeletedMeal,
    bool clearLastDeletedMeal = false,
    int? saveCounter,
    int? deleteCounter,
    String? message,
    bool clearMessage = false,
    bool? checkingFood,
    String? notice,
    int? noticeCounter,
  }) {
    return MealsState(
      status: status ?? this.status,
      meals: meals ?? this.meals,
      selectedMeal: clearSelectedMeal
          ? null
          : (selectedMeal ?? this.selectedMeal),
      draft: clearDraft ? null : (draft ?? this.draft),
      lastSavedMeal: lastSavedMeal ?? this.lastSavedMeal,
      lastDeletedMeal: clearLastDeletedMeal
          ? null
          : (lastDeletedMeal ?? this.lastDeletedMeal),
      saveCounter: saveCounter ?? this.saveCounter,
      deleteCounter: deleteCounter ?? this.deleteCounter,
      message: clearMessage ? null : (message ?? this.message),
      checkingFood: checkingFood ?? this.checkingFood,
      notice: notice ?? this.notice,
      noticeCounter: noticeCounter ?? this.noticeCounter,
    );
  }
}

class MealsBloc extends Bloc<MealsEvent, MealsState> {
  MealsBloc({
    required this.getRecentMeals,
    required this.saveMeal,
    required this.deleteMeal,
    MealsRepository? mealsRepository,
    FindBestFoodMatch? findBestFoodMatch,
    EstimateFoodNutrition? estimateFoodNutrition,
  }) : _mealsRepository = mealsRepository,
       _findBestFoodMatch = findBestFoodMatch,
       _estimateFoodNutrition = estimateFoodNutrition,
       super(const MealsState()) {
    on<MealsStarted>(_onStarted);
    on<MealSelected>(_onMealSelected);
    on<MealScanResultReady>(_onScanResultReady);
    on<MealManualDraftStarted>(_onManualDraftStarted);
    on<MealEditDraftStarted>(_onEditDraftStarted);
    on<MealDraftMetadataUpdated>(_onDraftMetadataUpdated);
    on<MealDraftFoodAdded>(_onDraftFoodAdded);
    on<MealDraftFoodUpdated>(_onDraftFoodUpdated);
    on<MealDraftFoodRemoved>(_onDraftFoodRemoved);
    on<MealDraftCleared>(_onDraftCleared);
    on<MealDraftConfirmed>(_onDraftConfirmed);
    on<MealSaveRequested>(_onSaveMeal);
    on<MealLogAgainRequested>(_onLogAgain);
    on<MealDeleteRequested>(_onDeleteMeal);
    on<MealDeleteUndoRequested>(_onUndoDelete);
    on<_MealsExternalReloadRequested>(_onExternalReload);

    _changesSub = _mealsRepository?.changes.listen((_) {
      if (!isClosed) {
        add(const _MealsExternalReloadRequested());
      }
    });
  }

  final GetRecentMeals getRecentMeals;
  final SaveMeal saveMeal;
  final DeleteMeal deleteMeal;
  final MealsRepository? _mealsRepository;

  /// Matches food names to reference nutrition; without it, names stay
  /// unmatched.
  final FindBestFoodMatch? _findBestFoodMatch;

  /// Checks typed food names with the AI service; without it, typed names
  /// use the closest catalog match.
  final EstimateFoodNutrition? _estimateFoodNutrition;
  StreamSubscription<void>? _changesSub;

  Future<void> _onStarted(MealsStarted event, Emitter<MealsState> emit) async {
    emit(state.copyWith(status: MealsStatus.loading, clearMessage: true));
    try {
      await _mealsRepository?.initialize();
      final meals = await getRecentMeals();
      emit(
        state.copyWith(
          status: MealsStatus.success,
          meals: meals,
          selectedMeal: _resolveSelectedMeal(meals, state.selectedMeal?.id),
          clearSelectedMeal: meals.isEmpty,
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          status: MealsStatus.failure,
          message: 'Unable to load meals: $e',
        ),
      );
    }
  }

  Future<void> _onExternalReload(
    _MealsExternalReloadRequested event,
    Emitter<MealsState> emit,
  ) async {
    try {
      final meals = await getRecentMeals();
      emit(
        state.copyWith(
          status: MealsStatus.success,
          meals: meals,
          selectedMeal: _resolveSelectedMeal(meals, state.selectedMeal?.id),
          clearSelectedMeal: meals.isEmpty,
        ),
      );
    } catch (_) {}
  }

  Future<void> _onMealSelected(
    MealSelected event,
    Emitter<MealsState> emit,
  ) async {
    final matched = _resolveSelectedMeal(state.meals, event.mealId);
    if (matched != null) {
      emit(state.copyWith(selectedMeal: matched));
      return;
    }
    final fromRepo = await _mealsRepository?.getMealById(event.mealId);
    if (fromRepo != null) {
      emit(state.copyWith(selectedMeal: fromRepo));
    }
  }

  Future<void> _onScanResultReady(
    MealScanResultReady event,
    Emitter<MealsState> emit,
  ) async {
    final now = DateTime.now();
    final scanned = event.scanned;

    final foods = <MealFoodItem>[
      for (final item in scanned.items)
        if (item.grams > 0)
          () {
            final allergens = Allergens.detect([item.name]);
            return MealFoodItem(
              name: capitalizeFirst(item.name),
              amount: item.grams.round().toString(),
              caloriesPer100g: item.calories / item.grams * 100,
              proteinPer100g: item.protein / item.grams * 100,
              carbsPer100g: item.carbs / item.grams * 100,
              fatPer100g: item.fat / item.grams * 100,
              // The review screen shows an alert for foods that match the
              // user's allergies.
              allergens: allergens,
              // A low-confidence estimate asks the user to check portions.
              warning: scanned.confidence == ScanConfidence.low,
            );
          }(),
    ];

    final confidence = switch (scanned.confidence) {
      ScanConfidence.high => 'high',
      ScanConfidence.medium => 'medium',
      ScanConfidence.low => 'low',
    };
    emit(
      state.copyWith(
        draft: MealDraft(
          name: capitalizeFirst(scanned.name),
          category: _slotAt(now),
          loggedAt: now,
          // The photo is not stored with the meal.
          imageUrl: '',
          photoBytes: event.photoBytes,
          scanNote:
              'Estimated from your photo (confidence: $confidence). '
                      '${scanned.note}'
                  .trim(),
          foods: foods,
          source: 'scan',
        ),
        clearMessage: true,
      ),
    );
  }

  /// The meal a new entry at [at] most likely is, from the order of the
  /// meals already eaten (owner decision, 2026-12-04), not the clock.
  String _slotAt(DateTime at) => MealSlotResolver.nextSlot(state.meals, at);

  Future<void> _onManualDraftStarted(
    MealManualDraftStarted event,
    Emitter<MealsState> emit,
  ) async {
    final now = event.loggedAt ?? DateTime.now();
    final category = event.category ?? _slotAt(now);
    emit(
      state.copyWith(
        draft: MealDraft(
          name: '$category meal',
          category: category,
          loggedAt: now,
          imageUrl: '',
          foods: const [],
          source: 'manual',
        ),
        clearMessage: true,
      ),
    );
  }

  void _onEditDraftStarted(
    MealEditDraftStarted event,
    Emitter<MealsState> emit,
  ) {
    final meal = event.meal;
    emit(
      state.copyWith(
        draft: MealDraft(
          editingMealId: meal.id,
          name: meal.name,
          category: meal.category,
          loggedAt: meal.effectiveLoggedAt,
          imageUrl: meal.imageUrl,
          foods: List<MealFoodItem>.of(meal.foods),
          source: 'edit',
          recipeId: meal.recipeId,
          plannedMealId: meal.plannedMealId,
        ),
        clearMessage: true,
      ),
    );
  }

  void _onDraftMetadataUpdated(
    MealDraftMetadataUpdated event,
    Emitter<MealsState> emit,
  ) {
    final current = state.draft;
    if (current == null) return;
    emit(
      state.copyWith(
        draft: current.copyWith(
          name: event.name,
          category: event.category,
          loggedAt: event.loggedAt,
        ),
        clearMessage: true,
      ),
    );
  }

  Future<void> _onDraftFoodAdded(
    MealDraftFoodAdded event,
    Emitter<MealsState> emit,
  ) async {
    var current =
        state.draft ??
        MealDraft(
          name: '${_slotAt(DateTime.now())} meal',
          category: _slotAt(DateTime.now()),
          loggedAt: DateTime.now(),
          imageUrl: '',
          foods: const [],
        );

    var resolved = event.item;
    // A typed name (from "Add a missed food") still has the default values;
    // a food picked from the catalog already has its own.
    if (resolved.caloriesPer100g == 130 &&
        resolved.proteinPer100g == 10 &&
        resolved.carbsPer100g == 15 &&
        resolved.fatPer100g == 4) {
      final lookup = await _lookUpTypedFood(resolved.name, emit);
      if (lookup.notFood) return;
      final ref = lookup.food;
      if (ref != null) {
        resolved = _itemFromReference(
          ref,
          amount: resolved.amount,
          unit: resolved.unit,
          warning: resolved.warning || lookup.unchecked,
        );
        // Without the AI check, keep the name the user typed.
        if (lookup.unchecked) {
          resolved = resolved.copyWith(name: event.item.name.trim());
        }
      } else if (lookup.unchecked) {
        resolved = resolved.copyWith(warning: true);
      }
      // The draft may have changed while the name was being checked.
      current = state.draft ?? current;
    }

    resolved = resolved.copyWith(name: capitalizeFirst(resolved.name));
    final updatedFoods = List<MealFoodItem>.of(current.foods)..add(resolved);
    final updatedName =
        current.source == 'manual' &&
            (current.name.endsWith('meal') || current.name.trim().isEmpty)
        ? resolved.name
        : current.name;

    emit(
      state.copyWith(
        draft: current.copyWith(name: updatedName, foods: updatedFoods),
        clearMessage: true,
      ),
    );
  }

  Future<void> _onDraftFoodUpdated(
    MealDraftFoodUpdated event,
    Emitter<MealsState> emit,
  ) async {
    var current = state.draft;
    if (current == null ||
        event.index < 0 ||
        event.index >= current.foods.length) {
      return;
    }

    final existing = current.foods[event.index];
    var updated = existing.copyWith(
      name: event.name,
      amount: event.amount,
      unit: event.unit,
      warning: event.warning,
    );

    if (event.name != null && event.name!.trim() != existing.name.trim()) {
      final lookup = await _lookUpTypedFood(event.name!, emit);
      // Not a food: keep the food as it was.
      if (lookup.notFood) return;
      final ref = lookup.food;
      if (ref != null) {
        updated = _itemFromReference(
          ref,
          amount: updated.amount,
          unit: updated.unit,
          warning: updated.warning || lookup.unchecked,
        );
        // The AI check corrects the name; otherwise keep the typed one.
        if (!lookup.checked) {
          updated = updated.copyWith(name: event.name!.trim());
        }
      } else if (lookup.unchecked) {
        updated = updated.copyWith(warning: true);
      }
      // The draft may have changed while the name was being checked.
      final latest = state.draft;
      if (latest == null || event.index >= latest.foods.length) return;
      current = latest;
    }

    final nextFoods = List<MealFoodItem>.of(current.foods);
    nextFoods[event.index] = updated.copyWith(
      name: capitalizeFirst(updated.name),
    );
    emit(
      state.copyWith(
        draft: current.copyWith(foods: nextFoods),
        clearMessage: true,
      ),
    );
  }

  void _onDraftFoodRemoved(
    MealDraftFoodRemoved event,
    Emitter<MealsState> emit,
  ) {
    final current = state.draft;
    if (current == null ||
        event.index < 0 ||
        event.index >= current.foods.length) {
      return;
    }
    final nextFoods = List<MealFoodItem>.of(current.foods)
      ..removeAt(event.index);
    emit(
      state.copyWith(
        draft: current.copyWith(foods: nextFoods),
        clearMessage: true,
      ),
    );
  }

  void _onDraftCleared(MealDraftCleared event, Emitter<MealsState> emit) {
    emit(state.copyWith(clearDraft: true, clearMessage: true));
  }

  Future<void> _onDraftConfirmed(
    MealDraftConfirmed event,
    Emitter<MealsState> emit,
  ) async {
    final draft = state.draft;
    if (draft == null || draft.foods.isEmpty) {
      emit(
        state.copyWith(
          status: MealsStatus.failure,
          message: 'Add at least one food item before saving.',
        ),
      );
      return;
    }

    final hasValidAmount = draft.foods.any((f) => f.numericAmount > 0);
    if (!hasValidAmount) {
      emit(
        state.copyWith(
          status: MealsStatus.failure,
          message: 'Enter a portion amount greater than zero.',
        ),
      );
      return;
    }

    final id = 'meal-${DateTime.now().microsecondsSinceEpoch}';
    final mealToSave = draft.toLoggedMeal(id: id);

    try {
      await saveMeal(mealToSave);
      final meals = await getRecentMeals();
      emit(
        state.copyWith(
          status: MealsStatus.success,
          meals: meals,
          selectedMeal: mealToSave,
          lastSavedMeal: mealToSave,
          saveCounter: state.saveCounter + 1,
          clearDraft: true,
          clearMessage: true,
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          status: MealsStatus.failure,
          message: 'Unable to save meal: $e',
        ),
      );
    }
  }

  Future<void> _onLogAgain(
    MealLogAgainRequested event,
    Emitter<MealsState> emit,
  ) {
    final source = event.meal;
    // A draft gives the new entry the usual time and serving labels.
    final copy = MealDraft(
      name: source.name,
      category: event.category,
      loggedAt: event.loggedAt,
      imageUrl: source.imageUrl,
      foods: source.foods,
      recipeId: source.recipeId,
    ).toLoggedMeal(id: 'meal-${DateTime.now().microsecondsSinceEpoch}');
    // The stored totals stay: a scanned meal's totals may not come from its
    // listed foods.
    return _onSaveMeal(
      MealSaveRequested(copy.copyWith(nutrition: source.nutrition)),
      emit,
    );
  }

  Future<void> _onSaveMeal(
    MealSaveRequested event,
    Emitter<MealsState> emit,
  ) async {
    try {
      final recalculated =
          event.meal.foods.isNotEmpty && event.meal.nutrition.calories == 0
          ? event.meal.copyWith(
              nutrition: MealNutrition.fromItems(event.meal.foods),
            )
          : event.meal;
      await saveMeal(recalculated);
      final meals = await getRecentMeals();
      emit(
        state.copyWith(
          status: MealsStatus.success,
          meals: meals,
          selectedMeal: recalculated,
          lastSavedMeal: recalculated,
          saveCounter: state.saveCounter + 1,
          clearMessage: true,
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          status: MealsStatus.failure,
          message: 'Unable to save meal: $e',
        ),
      );
    }
  }

  Future<void> _onDeleteMeal(
    MealDeleteRequested event,
    Emitter<MealsState> emit,
  ) async {
    try {
      final deleted = _resolveSelectedMeal(state.meals, event.id);
      await deleteMeal(event.id);
      final meals = await getRecentMeals();
      emit(
        state.copyWith(
          status: MealsStatus.success,
          meals: meals,
          selectedMeal: meals.isNotEmpty ? meals.first : null,
          clearSelectedMeal: meals.isEmpty,
          lastDeletedMeal: deleted,
          deleteCounter: state.deleteCounter + 1,
          clearMessage: true,
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          status: MealsStatus.failure,
          message: 'Unable to delete meal: $e',
        ),
      );
    }
  }

  Future<void> _onUndoDelete(
    MealDeleteUndoRequested event,
    Emitter<MealsState> emit,
  ) async {
    final deleted = state.lastDeletedMeal;
    if (deleted == null) return;
    try {
      await saveMeal(deleted);
      final meals = await getRecentMeals();
      emit(
        state.copyWith(
          status: MealsStatus.success,
          meals: meals,
          selectedMeal: deleted,
          clearLastDeletedMeal: true,
          clearMessage: true,
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          status: MealsStatus.failure,
          message: 'Unable to restore meal: $e',
        ),
      );
    }
  }

  LoggedMeal? _resolveSelectedMeal(List<LoggedMeal> meals, String? targetId) {
    if (meals.isEmpty) return null;
    if (targetId != null) {
      for (final meal in meals) {
        if (meal.id == targetId) return meal;
      }
    }
    return meals.first;
  }

  /// Finds nutrition for a food name the user typed: an exact catalog name
  /// first, then the AI check, then (when the AI cannot answer) the closest
  /// catalog match. Emits [MealsState.checkingFood] while the AI answers and
  /// a [MealsState.notice] when the user should know about the result.
  Future<_TypedFoodLookup> _lookUpTypedFood(
    String name,
    Emitter<MealsState> emit,
  ) async {
    final typed = name.trim();
    final match = await _findBestFoodMatch?.call(typed);
    final estimate = _estimateFoodNutrition;
    if (estimate == null ||
        (match != null && match.name.toLowerCase() == typed.toLowerCase())) {
      return _TypedFoodLookup(food: match);
    }

    emit(state.copyWith(checkingFood: true, clearMessage: true));
    try {
      final food = await estimate(typed);
      if (food == null) {
        emit(
          state.copyWith(
            checkingFood: false,
            notice:
                '“$typed” doesn’t look like a food. Check the '
                'name and try again.',
            noticeCounter: state.noticeCounter + 1,
          ),
        );
        return const _TypedFoodLookup(notFood: true);
      }
      emit(state.copyWith(checkingFood: false));
      return _TypedFoodLookup(food: food, checked: true);
    } on FoodEstimateException catch (error) {
      emit(
        state.copyWith(
          checkingFood: false,
          notice: error.failure == FoodEstimateFailure.quota
              ? 'The AI usage limit is reached for now, so “$typed” '
                    'has a rough estimate. Check its portion.'
              : 'Couldn’t check “$typed” right now, so its '
                    'nutrition is a rough estimate. Check its portion.',
          noticeCounter: state.noticeCounter + 1,
        ),
      );
      return _TypedFoodLookup(food: match, unchecked: true);
    }
  }

  MealFoodItem _itemFromReference(
    FoodNutritionItem ref, {
    required String amount,
    String? unit,
    bool warning = false,
  }) {
    return MealFoodItem(
      name: ref.name,
      amount: amount,
      unit: unit ?? ref.defaultUnit,
      warning: warning,
      caloriesPer100g: ref.caloriesPer100g,
      proteinPer100g: ref.proteinPer100g,
      carbsPer100g: ref.carbsPer100g,
      fatPer100g: ref.fatPer100g,
      gramsPerServing: ref.gramsPerServing,
      gramsPerPiece: ref.gramsPerPiece,
      allergens: ref.allergens,
    );
  }

  @override
  Future<void> close() {
    _changesSub?.cancel();
    return super.close();
  }
}

/// The result of looking up a typed food name.
class _TypedFoodLookup {
  const _TypedFoodLookup({
    this.food,
    this.checked = false,
    this.unchecked = false,
    this.notFood = false,
  });

  /// The reference nutrition to use, if any.
  final FoodNutritionItem? food;

  /// [food] comes from the AI check (with a corrected name).
  final bool checked;

  /// The AI check was needed but could not answer.
  final bool unchecked;

  /// The AI check says the name is not a food or drink.
  final bool notFood;
}
