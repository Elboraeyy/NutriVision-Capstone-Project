import '../../domain/entities/daily_meal_plan.dart';

enum MealPlanStatus { initial, loading, success, failure }

/// State representation for meal plan flows.
class MealPlanState {
  const MealPlanState({
    this.status = MealPlanStatus.initial,
    this.activePlan,
    this.draftPlan,
    required this.selectedDate,
    this.weekPlans = const {},
    this.activeWeekStart,
    this.isLoadingWeek = false,
    this.isGeneratingAi = false,
    this.isCyclingMeal = false,
    this.cyclingMealId,
    this.errorMessage,
    this.feedbackMessage,
  });

  final MealPlanStatus status;
  final DailyMealPlan? activePlan;
  final DailyMealPlan? draftPlan;
  final DateTime selectedDate;
  final Map<String, DailyMealPlan> weekPlans;
  final DateTime? activeWeekStart;
  final bool isLoadingWeek;
  final bool isGeneratingAi;
  final bool isCyclingMeal;
  final String? cyclingMealId;
  final String? errorMessage;
  final String? feedbackMessage;

  static String dateKey(DateTime date) {
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '${date.year}-$m-$d';
  }

  MealPlanState copyWith({
    MealPlanStatus? status,
    DailyMealPlan? activePlan,
    DailyMealPlan? draftPlan,
    DateTime? selectedDate,
    Map<String, DailyMealPlan>? weekPlans,
    DateTime? activeWeekStart,
    bool? isLoadingWeek,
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
      draftPlan: clearDraft ? null : (draftPlan ?? this.draftPlan),
      selectedDate: selectedDate ?? this.selectedDate,
      weekPlans: weekPlans ?? this.weekPlans,
      activeWeekStart: activeWeekStart ?? this.activeWeekStart,
      isLoadingWeek: isLoadingWeek ?? this.isLoadingWeek,
      isGeneratingAi: isGeneratingAi ?? this.isGeneratingAi,
      isCyclingMeal: isCyclingMeal ?? this.isCyclingMeal,
      cyclingMealId: cyclingMealId ?? this.cyclingMealId,
      errorMessage: errorMessage,
      feedbackMessage: feedbackMessage,
    );
  }
}
