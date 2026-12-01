import '../../domain/entities/daily_meal_plan.dart';
import '../../domain/entities/planned_meal.dart';

enum MealPlanStatus { initial, loading, success, failure }

/// State representation for meal plan flows.
class MealPlanState {
  const MealPlanState({
    this.status = MealPlanStatus.initial,
    this.activePlan,
    this.draftDays = const [],
    this.selectedDraftDayIndex = 0,
    required this.selectedDate,
    this.isGeneratingAi = false,
    this.isCyclingMeal = false,
    this.cyclingMealId,
    this.errorMessage,
    this.feedbackMessage,
  });

  final MealPlanStatus status;
  final DailyMealPlan? activePlan;

  /// Every day of the unsaved draft, in date order; empty when no draft.
  final List<DailyMealPlan> draftDays;

  /// The draft day currently under review.
  final int selectedDraftDayIndex;
  final DateTime selectedDate;
  final bool isGeneratingAi;
  final bool isCyclingMeal;
  final String? cyclingMealId;
  final String? errorMessage;
  final String? feedbackMessage;

  bool get hasDraft => draftDays.isNotEmpty;

  /// The draft day under review, or null when there is no draft.
  DailyMealPlan? get draftPlan => draftDays.isEmpty
      ? null
      : draftDays[selectedDraftDayIndex.clamp(0, draftDays.length - 1)];

  /// Index of the draft day that holds [mealId], or -1.
  int draftDayIndexOf(String mealId) =>
      draftDays.indexWhere((day) => day.meals.any((m) => m.id == mealId));

  /// The draft meal with [mealId] on any day, or null.
  PlannedMeal? findDraftMeal(String mealId) {
    for (final day in draftDays) {
      for (final meal in day.meals) {
        if (meal.id == mealId) return meal;
      }
    }
    return null;
  }

  static String dateKey(DateTime date) {
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '${date.year}-$m-$d';
  }

  MealPlanState copyWith({
    MealPlanStatus? status,
    DailyMealPlan? activePlan,
    List<DailyMealPlan>? draftDays,
    int? selectedDraftDayIndex,
    DateTime? selectedDate,
    bool? isGeneratingAi,
    bool? isCyclingMeal,
    String? cyclingMealId,
    String? errorMessage,
    String? feedbackMessage,
    bool clearDraft = false,
  }) {
    return MealPlanState(
      status: status ?? this.status,
      activePlan: activePlan ?? this.activePlan,
      draftDays: clearDraft ? const [] : (draftDays ?? this.draftDays),
      selectedDraftDayIndex: clearDraft
          ? 0
          : (selectedDraftDayIndex ?? this.selectedDraftDayIndex),
      selectedDate: selectedDate ?? this.selectedDate,
      isGeneratingAi: isGeneratingAi ?? this.isGeneratingAi,
      isCyclingMeal: isCyclingMeal ?? this.isCyclingMeal,
      cyclingMealId: cyclingMealId ?? this.cyclingMealId,
      errorMessage: errorMessage,
      feedbackMessage: feedbackMessage,
    );
  }
}
