import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/utils/calendar_days.dart';

import '../../domain/entities/daily_meal_plan.dart';
import '../../domain/entities/plan_nutrition.dart';
import '../../domain/entities/planned_meal.dart';
import '../../domain/repositories/meal_plan_repository.dart';
import '../../domain/usecases/add_meal_to_plan.dart';
import '../../domain/usecases/approve_meal_plan.dart';
import '../../domain/usecases/copy_meal_plan_day.dart';
import '../../domain/usecases/cycle_alternative_meal.dart';
import '../../domain/usecases/generate_ai_meal_plan.dart';
import '../../domain/usecases/get_meal_plan.dart';
import 'meal_plan_event.dart';
import 'meal_plan_state.dart';

export 'meal_plan_event.dart';
export 'meal_plan_state.dart';

class _MealPlanExternalReloadRequested extends MealPlanEvent {
  const _MealPlanExternalReloadRequested();
}

/// Bloc managing daily meal plans, multi-day draft generation, meal cycling,
/// and plan approval.
class MealPlanBloc extends Bloc<MealPlanEvent, MealPlanState> {
  MealPlanBloc({
    required this.getMealPlan,
    required this.generateAiMealPlan,
    required this.cycleAlternativeMeal,
    required this.approveMealPlan,
    this.addMealToPlan,
    this.copyMealPlanDay,
    MealPlanRepository? repository,
  }) : _repository = repository,
       super(MealPlanState(selectedDate: DateTime.now())) {
    on<MealPlanStarted>(_onStarted);
    on<MealPlanDateChanged>(_onDateChanged);
    on<MealPlanAiGenerationRequested>(_onAiGenerationRequested);
    on<MealPlanDraftDayChanged>(_onDraftDayChanged);
    on<MealPlanAlternativeCycled>(_onAlternativeCycled);
    on<MealPlanMealReplaced>(_onMealReplaced);
    on<MealPlanMealAdded>(_onMealAdded);
    on<MealPlanApproved>(_onApproved);
    on<MealPlanDayCopied>(_onDayCopied);
    on<_MealPlanExternalReloadRequested>(_onExternalReload);

    _changesSub = _repository?.changes.listen((_) {
      if (!isClosed) {
        add(const _MealPlanExternalReloadRequested());
      }
    });
  }

  final GetMealPlan getMealPlan;
  final GenerateAiMealPlan generateAiMealPlan;
  final CycleAlternativeMeal cycleAlternativeMeal;
  final ApproveMealPlan approveMealPlan;
  final AddMealToPlan? addMealToPlan;
  final CopyMealPlanDay? copyMealPlanDay;
  final MealPlanRepository? _repository;
  StreamSubscription<void>? _changesSub;

  Future<void> _onStarted(
    MealPlanStarted event,
    Emitter<MealPlanState> emit,
  ) async {
    final targetDate = event.date ?? state.selectedDate;
    emit(
      state.copyWith(status: MealPlanStatus.loading, selectedDate: targetDate),
    );

    try {
      await _repository?.initialize();
      final plan = await getMealPlan(targetDate);
      emit(state.copyWith(status: MealPlanStatus.success, activePlan: plan));
    } catch (e) {
      emit(
        state.copyWith(
          status: MealPlanStatus.failure,
          errorMessage: 'Failed to load meal plan: $e',
        ),
      );
    }
  }

  Future<void> _onExternalReload(
    _MealPlanExternalReloadRequested event,
    Emitter<MealPlanState> emit,
  ) async {
    try {
      final plan = await getMealPlan(state.selectedDate);
      emit(state.copyWith(status: MealPlanStatus.success, activePlan: plan));
    } catch (_) {}
  }

  Future<void> _onDateChanged(
    MealPlanDateChanged event,
    Emitter<MealPlanState> emit,
  ) async {
    emit(
      state.copyWith(
        status: MealPlanStatus.loading,
        selectedDate: event.newDate,
      ),
    );

    try {
      final plan = await getMealPlan(event.newDate);
      emit(state.copyWith(status: MealPlanStatus.success, activePlan: plan));
    } catch (e) {
      emit(
        state.copyWith(
          status: MealPlanStatus.failure,
          errorMessage: 'Failed to load plan for date: $e',
        ),
      );
    }
  }

  Future<void> _onAiGenerationRequested(
    MealPlanAiGenerationRequested event,
    Emitter<MealPlanState> emit,
  ) async {
    emit(state.copyWith(isGeneratingAi: true, errorMessage: null));

    try {
      final start = event.startDate ?? DateTime.now();
      final days = await generateAiMealPlan(
        goal: event.goal,
        startDate: DateTime(start.year, start.month, start.day),
        durationDays: event.durationDays,
        availableFoods: event.availableFoods,
        mealPattern: event.mealPattern,
        includeAiRecipes: event.includeAiRecipes,
      );
      if (days.isEmpty) throw StateError('Empty draft');

      emit(
        state.copyWith(
          isGeneratingAi: false,
          draftDays: List.unmodifiable(days),
          selectedDraftDayIndex: 0,
          feedbackMessage: days.length > 1
              ? '${days.length}-day draft ready. Review each day below.'
              : 'Draft plan ready. Review the meals below.',
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          isGeneratingAi: false,
          errorMessage: 'Couldn’t generate a draft plan. Try again.',
        ),
      );
    }
  }

  void _onDraftDayChanged(
    MealPlanDraftDayChanged event,
    Emitter<MealPlanState> emit,
  ) {
    if (!state.hasDraft) return;
    final index = event.dayIndex.clamp(0, state.draftDays.length - 1);
    if (index == state.selectedDraftDayIndex) return;
    emit(state.copyWith(selectedDraftDayIndex: index));
  }

  /// The title of the draft or planned meal [mealId], if shown.
  String? _mealTitle(String mealId) {
    for (final day in [...state.draftDays, ?state.activePlan]) {
      for (final meal in day.meals) {
        if (meal.id == mealId) return meal.title;
      }
    }
    return null;
  }

  Future<void> _onAlternativeCycled(
    MealPlanAlternativeCycled event,
    Emitter<MealPlanState> emit,
  ) async {
    emit(state.copyWith(isCyclingMeal: true, cyclingMealId: event.mealId));

    try {
      final newMeal = await cycleAlternativeMeal(
        event.mealId,
        includeAiRecipes: event.includeAiRecipes,
        currentTitle: _mealTitle(event.mealId),
      );

      if (event.isForDraft && state.hasDraft) {
        emit(
          state.copyWith(
            isCyclingMeal: false,
            cyclingMealId: null,
            draftDays: _replaceInDraft(event.mealId, newMeal),
            feedbackMessage: 'Swapped ${newMeal.title}',
          ),
        );
      } else if (state.activePlan != null) {
        final currentActive = state.activePlan!;
        await _repository?.replaceMeal(
          currentActive.date,
          event.mealId,
          newMeal,
        );
        emit(
          state.copyWith(
            isCyclingMeal: false,
            cyclingMealId: null,
            activePlan: _replaceInPlan(currentActive, event.mealId, newMeal),
            feedbackMessage: 'Swapped ${newMeal.title}',
          ),
        );
      } else {
        emit(state.copyWith(isCyclingMeal: false, cyclingMealId: null));
      }
    } catch (e) {
      emit(
        state.copyWith(
          isCyclingMeal: false,
          cyclingMealId: null,
          errorMessage: 'Failed to cycle alternative meal: $e',
        ),
      );
    }
  }

  Future<void> _onMealReplaced(
    MealPlanMealReplaced event,
    Emitter<MealPlanState> emit,
  ) async {
    if (event.isForDraft && state.hasDraft) {
      emit(
        state.copyWith(
          draftDays: _replaceInDraft(event.mealId, event.newMeal),
          feedbackMessage: 'Meal replaced with ${event.newMeal.title}',
        ),
      );
    } else if (state.activePlan != null) {
      final currentActive = state.activePlan!;
      try {
        await _repository?.replaceMeal(
          currentActive.date,
          event.mealId,
          event.newMeal,
        );
        emit(
          state.copyWith(
            activePlan: _replaceInPlan(
              currentActive,
              event.mealId,
              event.newMeal,
            ),
            feedbackMessage: 'Meal replaced with ${event.newMeal.title}',
          ),
        );
      } catch (_) {
        emit(
          state.copyWith(errorMessage: 'Couldn’t replace the meal. Try again.'),
        );
      }
    }
  }

  Future<void> _onMealAdded(
    MealPlanMealAdded event,
    Emitter<MealPlanState> emit,
  ) async {
    try {
      if (addMealToPlan != null) {
        await addMealToPlan!(event.date, event.meal);
      } else {
        await _repository?.addMealToDate(event.date, event.meal);
      }
      final updated = await getMealPlan(state.selectedDate);
      emit(
        state.copyWith(
          status: MealPlanStatus.success,
          activePlan: updated,
          feedbackMessage: 'Added ${event.meal.title} to your plan!',
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          status: MealPlanStatus.failure,
          errorMessage: 'Couldn’t add the recipe to your plan. Try again.',
        ),
      );
    }
  }

  Future<void> _onDayCopied(
    MealPlanDayCopied event,
    Emitter<MealPlanState> emit,
  ) async {
    final targets = [
      for (var i = 1; i <= event.days; i++) CalendarDays.add(event.from, i),
    ];
    try {
      if (copyMealPlanDay != null) {
        await copyMealPlanDay!(event.from, targets);
      } else if (_repository != null) {
        await _repository.copyDay(event.from, targets);
      } else {
        throw StateError('No meal plan repository.');
      }
      final updated = await getMealPlan(state.selectedDate);
      emit(
        state.copyWith(
          status: MealPlanStatus.success,
          activePlan: updated,
          feedbackMessage: event.days == 1
              ? 'Copied to tomorrow.'
              : 'Copied to the next ${event.days} days.',
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          status: MealPlanStatus.failure,
          errorMessage: 'Couldn’t copy this day. Try again.',
        ),
      );
    }
  }

  Future<void> _onApproved(
    MealPlanApproved event,
    Emitter<MealPlanState> emit,
  ) async {
    final days = state.draftDays;
    if (days.isEmpty) return;
    emit(state.copyWith(status: MealPlanStatus.loading));
    try {
      await approveMealPlan(days);
      final refreshed = await getMealPlan(state.selectedDate);
      emit(
        state.copyWith(
          status: MealPlanStatus.success,
          activePlan: refreshed,
          clearDraft: true,
          feedbackMessage: days.length > 1
              ? 'All ${days.length} days saved to your Meal Plan.'
              : 'Plan saved to your Meal Plan.',
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          status: MealPlanStatus.failure,
          errorMessage: 'Couldn’t save your plan. Try again.',
        ),
      );
    }
  }

  /// Replaces [mealId] on the one draft day that holds it; other days and
  /// meals are untouched.
  List<DailyMealPlan> _replaceInDraft(String mealId, PlannedMeal newMeal) {
    final dayIndex = state.draftDayIndexOf(mealId);
    if (dayIndex < 0) return state.draftDays;
    final days = List<DailyMealPlan>.of(state.draftDays);
    days[dayIndex] = _replaceInPlan(days[dayIndex], mealId, newMeal);
    return List.unmodifiable(days);
  }

  DailyMealPlan _replaceInPlan(
    DailyMealPlan plan,
    String mealId,
    PlannedMeal newMeal,
  ) {
    final updatedMeals = plan.meals
        .map((m) => m.id == mealId ? newMeal.copyWith(id: mealId) : m)
        .toList(growable: false);
    return plan.copyWith(
      meals: updatedMeals,
      nutrition: _recalculateNutrition(updatedMeals, plan.nutrition),
    );
  }

  PlanNutrition _recalculateNutrition(
    List<PlannedMeal> meals,
    PlanNutrition current,
  ) {
    return PlanNutrition.fromMeals(
      meals,
      targetCalories: current.targetCalories,
      targetProteinGrams: current.targetProteinGrams,
      targetCarbsGrams: current.targetCarbsGrams,
      targetFatGrams: current.targetFatGrams,
    );
  }

  @override
  Future<void> close() {
    _changesSub?.cancel();
    return super.close();
  }
}
