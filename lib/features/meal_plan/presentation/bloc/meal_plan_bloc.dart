import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/daily_meal_plan.dart';
import '../../domain/entities/plan_nutrition.dart';
import '../../domain/entities/planned_meal.dart';
import '../../domain/repositories/meal_plan_repository.dart';
import '../../domain/usecases/add_meal_to_plan.dart';
import '../../domain/usecases/approve_meal_plan.dart';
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

/// Bloc managing daily meal plans, AI draft generation, meal cycling, and plan approval.
class MealPlanBloc extends Bloc<MealPlanEvent, MealPlanState> {
  MealPlanBloc({
    required this.getMealPlan,
    required this.generateAiMealPlan,
    required this.cycleAlternativeMeal,
    required this.approveMealPlan,
    this.addMealToPlan,
    MealPlanRepository? repository,
  }) : _repository = repository,
       super(MealPlanState(selectedDate: DateTime.now())) {
    on<MealPlanStarted>(_onStarted);
    on<MealPlanDateChanged>(_onDateChanged);
    on<MealPlanAiGenerationRequested>(_onAiGenerationRequested);
    on<MealPlanAlternativeCycled>(_onAlternativeCycled);
    on<MealPlanMealReplaced>(_onMealReplaced);
    on<MealPlanMealAdded>(_onMealAdded);
    on<MealPlanWeekRequested>(_onWeekRequested);
    on<MealPlanApproved>(_onApproved);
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
      final weekMap = state.activeWeekStart != null
          ? await _loadWeekMap(state.activeWeekStart!)
          : state.weekPlans;
      emit(
        state.copyWith(
          status: MealPlanStatus.success,
          activePlan: plan,
          weekPlans: weekMap,
        ),
      );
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
      final draft = await generateAiMealPlan(
        goal: event.goal,
        durationDays: event.durationDays,
        availableFoods: event.availableFoods,
        mealPattern: event.mealPattern,
      );

      emit(
        state.copyWith(
          isGeneratingAi: false,
          draftPlan: draft,
          feedbackMessage: 'Generated draft plan tailored to your profile!',
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          isGeneratingAi: false,
          errorMessage: 'Failed to generate AI plan: $e',
        ),
      );
    }
  }

  Future<void> _onAlternativeCycled(
    MealPlanAlternativeCycled event,
    Emitter<MealPlanState> emit,
  ) async {
    emit(state.copyWith(isCyclingMeal: true, cyclingMealId: event.mealId));

    try {
      final newMeal = await cycleAlternativeMeal(event.mealId);

      if (event.isForDraft && state.draftPlan != null) {
        final currentDraft = state.draftPlan!;
        final updatedMeals = currentDraft.meals
            .map((m) => m.id == event.mealId ? newMeal : m)
            .toList(growable: false);

        final recalculatedNutrition = _recalculateNutrition(
          updatedMeals,
          currentDraft.nutrition,
        );

        emit(
          state.copyWith(
            isCyclingMeal: false,
            cyclingMealId: null,
            draftPlan: currentDraft.copyWith(
              meals: updatedMeals,
              nutrition: recalculatedNutrition,
            ),
            feedbackMessage: 'Swapped ${newMeal.title}',
          ),
        );
      } else if (state.activePlan != null) {
        final currentActive = state.activePlan!;
        final updatedMeals = currentActive.meals
            .map((m) => m.id == event.mealId ? newMeal : m)
            .toList(growable: false);

        final recalculatedNutrition = _recalculateNutrition(
          updatedMeals,
          currentActive.nutrition,
        );

        await _repository?.replaceMeal(event.mealId, newMeal);

        emit(
          state.copyWith(
            isCyclingMeal: false,
            cyclingMealId: null,
            activePlan: currentActive.copyWith(
              meals: updatedMeals,
              nutrition: recalculatedNutrition,
            ),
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
    if (event.isForDraft && state.draftPlan != null) {
      final currentDraft = state.draftPlan!;
      final updatedMeals = currentDraft.meals
          .map((m) => m.id == event.mealId ? event.newMeal : m)
          .toList(growable: false);

      final nutrition = _recalculateNutrition(
        updatedMeals,
        currentDraft.nutrition,
      );

      emit(
        state.copyWith(
          draftPlan: currentDraft.copyWith(
            meals: updatedMeals,
            nutrition: nutrition,
          ),
          feedbackMessage: 'Meal replaced with ${event.newMeal.title}',
        ),
      );
    } else if (state.activePlan != null) {
      final currentActive = state.activePlan!;
      final updatedMeals = currentActive.meals
          .map((m) => m.id == event.mealId ? event.newMeal : m)
          .toList(growable: false);

      final nutrition = _recalculateNutrition(
        updatedMeals,
        currentActive.nutrition,
      );

      await _repository?.replaceMeal(event.mealId, event.newMeal);

      emit(
        state.copyWith(
          activePlan: currentActive.copyWith(
            meals: updatedMeals,
            nutrition: nutrition,
          ),
          feedbackMessage: 'Meal replaced with ${event.newMeal.title}',
        ),
      );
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
      final weekMap = state.activeWeekStart != null
          ? await _loadWeekMap(state.activeWeekStart!)
          : state.weekPlans;
      emit(
        state.copyWith(
          status: MealPlanStatus.success,
          activePlan: updated,
          weekPlans: weekMap,
          feedbackMessage: 'Added ${event.meal.title} to your plan!',
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          status: MealPlanStatus.failure,
          errorMessage: 'Failed to add meal to plan: $e',
        ),
      );
    }
  }

  Future<void> _onWeekRequested(
    MealPlanWeekRequested event,
    Emitter<MealPlanState> emit,
  ) async {
    final normalizedStart = DateTime(
      event.weekStart.year,
      event.weekStart.month,
      event.weekStart.day,
    );
    emit(state.copyWith(isLoadingWeek: true, activeWeekStart: normalizedStart));
    try {
      await _repository?.initialize();
      final map = await _loadWeekMap(normalizedStart);
      emit(
        state.copyWith(
          isLoadingWeek: false,
          weekPlans: map,
          activeWeekStart: normalizedStart,
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          isLoadingWeek: false,
          errorMessage: 'Failed to load weekly plan: $e',
        ),
      );
    }
  }

  Future<Map<String, DailyMealPlan>> _loadWeekMap(DateTime weekStart) async {
    final days = List<DateTime>.generate(
      7,
      (i) => weekStart.add(Duration(days: i)),
      growable: false,
    );
    final loaded = await Future.wait(days.map((d) => getMealPlan(d)));
    final map = <String, DailyMealPlan>{};
    for (var i = 0; i < days.length; i++) {
      map[MealPlanState.dateKey(days[i])] = loaded[i];
    }
    return map;
  }

  Future<void> _onApproved(
    MealPlanApproved event,
    Emitter<MealPlanState> emit,
  ) async {
    emit(state.copyWith(status: MealPlanStatus.loading));
    try {
      await approveMealPlan(event.plan);
      final refreshed = await getMealPlan(state.selectedDate);
      final weekMap = state.activeWeekStart != null
          ? await _loadWeekMap(state.activeWeekStart!)
          : state.weekPlans;
      emit(
        state.copyWith(
          status: MealPlanStatus.success,
          activePlan: refreshed,
          weekPlans: weekMap,
          clearDraft: true,
          feedbackMessage: 'Plan approved and saved to your schedule!',
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          status: MealPlanStatus.failure,
          errorMessage: 'Failed to approve plan: $e',
        ),
      );
    }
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
