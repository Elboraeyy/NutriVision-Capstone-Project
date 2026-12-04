import '../../domain/entities/planned_meal.dart';

/// Base event for [MealPlanBloc].
abstract class MealPlanEvent {
  const MealPlanEvent();
}

/// Dispatched to load the plan for a date.
class MealPlanStarted extends MealPlanEvent {
  const MealPlanStarted([this.date]);

  final DateTime? date;
}

/// Dispatched to change the selected date.
class MealPlanDateChanged extends MealPlanEvent {
  const MealPlanDateChanged(this.newDate);

  final DateTime newDate;
}

/// Dispatched when the user requests a meal plan draft covering
/// [durationDays] consecutive days from [startDate] (today when omitted).
class MealPlanAiGenerationRequested extends MealPlanEvent {
  const MealPlanAiGenerationRequested({
    this.goal = '',
    this.startDate,
    this.durationDays = 1,
    this.availableFoods = const [],
    this.mealPattern = '3 meals + 1 snack',
    this.includeAiRecipes = false,
  });

  final String goal;
  final DateTime? startDate;
  final int durationDays;
  final List<String> availableFoods;
  final String mealPattern;

  /// Mix in recipes the AI writes (only when the user allows sharing their
  /// context with the AI).
  final bool includeAiRecipes;
}

/// Dispatched to review another day of a multi-day draft.
class MealPlanDraftDayChanged extends MealPlanEvent {
  const MealPlanDraftDayChanged(this.dayIndex);

  final int dayIndex;
}

/// Dispatched to cycle an alternative meal for a meal slot.
class MealPlanAlternativeCycled extends MealPlanEvent {
  const MealPlanAlternativeCycled({
    required this.mealId,
    this.isForDraft = false,
    this.includeAiRecipes = false,
  });

  final String mealId;
  final bool isForDraft;

  /// AI-written meals may be offered (the user allows the AI context).
  final bool includeAiRecipes;
}

/// Dispatched to replace a meal with a specific item.
class MealPlanMealReplaced extends MealPlanEvent {
  const MealPlanMealReplaced({
    required this.mealId,
    required this.newMeal,
    this.isForDraft = false,
  });

  final String mealId;
  final PlannedMeal newMeal;
  final bool isForDraft;
}

/// Dispatched when adding a recipe or meal to a chosen date slot.
class MealPlanMealAdded extends MealPlanEvent {
  const MealPlanMealAdded({required this.date, required this.meal});

  final DateTime date;
  final PlannedMeal meal;
}

/// Copies the meals planned on [from] to the next [days] days.
class MealPlanDayCopied extends MealPlanEvent {
  const MealPlanDayCopied({required this.from, required this.days});

  final DateTime from;
  final int days;
}

/// Dispatched when approving and saving every day of the current draft.
class MealPlanApproved extends MealPlanEvent {
  const MealPlanApproved();
}
