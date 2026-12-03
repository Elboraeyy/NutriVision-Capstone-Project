import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/theme/app_system_ui.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../../../core/widgets/app_floating_navigation_bar.dart';
import '../../../../core/widgets/app_segmented_tabs.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../meal_plan/presentation/bloc/meal_plan_bloc.dart';
import '../../../meal_plan/presentation/widgets/meal_plan_widgets.dart';
import '../../../home/domain/entities/home_dashboard.dart';
import '../../../home/presentation/bloc/home_bloc.dart';
import '../../../onboarding/presentation/bloc/onboarding_bloc.dart';
import '../../../recommendations/presentation/bloc/recommendations_bloc.dart';
import '../../domain/entities/logged_meal.dart';
import '../../domain/entities/meal_draft.dart';
import '../../domain/entities/meal_food_item.dart';
import '../../domain/entities/meal_nutrition.dart';
import '../bloc/meals_bloc.dart';
import '../widgets/food_diary_widgets.dart';
import '../../../../core/widgets/app_date_switcher.dart';
import '../../../../core/widgets/app_meal_suggestion_card.dart';
import '../widgets/meal_saved_sheet.dart';

/// Meal slot shown as a section of the diary.
typedef _DiarySlot = ({
  String category,
  String title,
  IconData icon,
  Color color,
});

/// Daily food diary grouped by meal slot, matching the Figma "View In diary"
/// frame (206:7319).
class FoodDiaryScreen extends StatefulWidget {
  const FoodDiaryScreen({super.key, this.initialDateIso});

  final String? initialDateIso;

  /// Flow header height below the status bar at the 390 reference width.
  static const double headerHeight = 140;

  @override
  State<FoodDiaryScreen> createState() => _FoodDiaryScreenState();
}

class _FoodDiaryScreenState extends State<FoodDiaryScreen> {
  static const List<_DiarySlot> _slots = [
    (
      category: 'Breakfast',
      title: 'Breakfast',
      icon: Icons.ramen_dining_outlined,
      color: AppColors.softGreen,
    ),
    (
      category: 'Lunch',
      title: 'Lunch',
      icon: Icons.lunch_dining_outlined,
      color: AppColors.yellow,
    ),
    (
      category: 'Dinner',
      title: 'Dinner',
      icon: Icons.dinner_dining_outlined,
      color: AppColors.surfaceGreen,
    ),
    (
      category: 'Snack',
      title: 'Snacks',
      icon: Icons.cookie_outlined,
      color: AppColors.peach,
    ),
  ];

  static final DateFormat _timeFormat = DateFormat('h:mm a');

  late DateTime _selectedDate;

  /// Id of the AI suggestion currently being saved; blocks repeated taps.
  String? _savingSuggestionId;

  /// Meals state when the current save was dispatched. Any later state is the
  /// result of this attempt, so a failure is caught even when the previous
  /// attempt already left the bloc in the failure status.
  MealsState? _stateAtSaveStart;

  @override
  void initState() {
    super.initState();
    final parsed = widget.initialDateIso != null
        ? DateTime.tryParse(widget.initialDateIso!)
        : null;
    final base = parsed ?? DateTime.now();
    _selectedDate = DateTime(base.year, base.month, base.day);
  }

  bool get _isToday => DateUtils.isSameDay(_selectedDate, DateTime.now());

  String get _selectedDateIso => DateFormat('yyyy-MM-dd').format(_selectedDate);

  void _changeDay(int days) {
    setState(() {
      _selectedDate = DateUtils.addDaysToDate(_selectedDate, days);
      _savingSuggestionId = null;
      _stateAtSaveStart = null;
    });
  }

  /// "Plan" in the Meals tab, on the same day.
  void _openPlan() {
    try {
      context.read<MealPlanBloc>().add(MealPlanDateChanged(_selectedDate));
    } on Object {
      // No meal plan state above (isolated tests).
    }
    context.go('/meal-plan');
  }

  void _openAddFood(String category) {
    context.pushNamed(
      'food-entry',
      queryParameters: {'category': category, 'date': _selectedDateIso},
    );
  }

  void _openMeal(LoggedMeal meal) {
    context.read<MealsBloc>().add(MealSelected(meal.id));
    context.pushNamed('meal-details', queryParameters: {'id': meal.id});
  }

  void _openSuggestion(MealSuggestion suggestion) {
    if (suggestion.recipeId.isNotEmpty) {
      try {
        context.read<RecommendationsBloc>().add(
          RecipeDetailsRequested(suggestion.recipeId),
        );
      } catch (_) {}
    }
    context.pushNamed(
      'recipe-details',
      queryParameters: suggestion.recipeId.isNotEmpty
          ? {'id': suggestion.recipeId}
          : const <String, String>{},
    );
  }

  String _suggestionId(String category) =>
      'diary-suggestion-$_selectedDateIso-${category.toLowerCase()}';

  /// Logs the suggestion to [category] on the selected day. The id is stable
  /// per day and slot, so a repeated save updates the same entry instead of
  /// adding another one.
  void _addSuggestion(MealSuggestion suggestion, String category) {
    final now = DateTime.now();
    final loggedAt = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      now.hour,
      now.minute,
    );
    final id = _suggestionId(category);
    final meal = LoggedMeal(
      id: id,
      name: suggestion.title,
      category: category,
      timeLabel: _timeFormat.format(loggedAt),
      servingLabel: '1 serving · Added from a suggestion',
      imageUrl: suggestion.imageUrl,
      nutrition: MealNutrition.fromTotals(
        calories: suggestion.calories,
        proteinGrams: suggestion.proteinGrams,
        carbsGrams: suggestion.carbsGrams,
        fatGrams: suggestion.fatGrams,
      ),
      foods: [
        MealFoodItem(
          name: suggestion.title,
          amount: '1',
          unit: 'serving',
          caloriesPer100g: suggestion.calories.toDouble(),
          proteinPer100g: suggestion.proteinGrams.toDouble(),
          carbsPer100g: suggestion.carbsGrams.toDouble(),
          fatPer100g: suggestion.fatGrams.toDouble(),
          gramsPerServing: 100,
        ),
      ],
      loggedAt: loggedAt,
      recipeId: suggestion.recipeId.isEmpty ? null : suggestion.recipeId,
    );
    final bloc = context.read<MealsBloc>();
    setState(() {
      _savingSuggestionId = id;
      _stateAtSaveStart = bloc.state;
    });
    bloc.add(MealSaveRequested(meal));
  }

  /// Meals swiped away while their delete runs; hidden so the dismissed
  /// card leaves the list at once.
  final Set<String> _deletingIds = {};
  StreamSubscription<MealsState>? _deleteSub;

  @override
  void dispose() {
    _deleteSub?.cancel();
    super.dispose();
  }

  /// Deletes [meal] (swipe or the screen-reader action) and offers Undo
  /// (owner request, 2026-12-03).
  void _deleteMeal(LoggedMeal meal) {
    final bloc = context.read<MealsBloc>();
    final start = bloc.state;
    setState(() => _deletingIds.add(meal.id));
    _deleteSub?.cancel();
    _deleteSub = bloc.stream.listen((state) {
      if (!mounted) return;
      if (state.deleteCounter > start.deleteCounter) {
        _deleteSub?.cancel();
        setState(() => _deletingIds.remove(meal.id));
        AppToast.show(
          context,
          message: 'Removed "${meal.name}" from your diary.',
          type: AppToastType.success,
          duration: const Duration(seconds: 5),
          actionLabel: 'Undo',
          onAction: () => bloc.add(const MealDeleteUndoRequested()),
        );
      } else if (state.status == MealsStatus.failure) {
        _deleteSub?.cancel();
        setState(() => _deletingIds.remove(meal.id));
        AppToast.show(
          context,
          message: 'Couldn’t remove this meal. Try again.',
          type: AppToastType.error,
        );
      }
    });
    bloc.add(MealDeleteRequested(meal.id));
  }

  /// Only states emitted after a suggestion save started are of interest.
  bool _listenForSaveResult(MealsState previous, MealsState current) =>
      _savingSuggestionId != null && !identical(current, _stateAtSaveStart);

  void _onMealsChanged(BuildContext context, MealsState state) {
    final savingId = _savingSuggestionId;
    final start = _stateAtSaveStart;
    if (savingId == null || start == null) return;
    final saved =
        state.saveCounter > start.saveCounter &&
        state.lastSavedMeal?.id == savingId;
    if (saved) {
      _finishSave();
      showMealSavedConfirmation(context, savedMeal: state.lastSavedMeal!);
    } else if (state.status == MealsStatus.failure) {
      // Re-enables "Add to diary" so the user can retry right away.
      _finishSave();
      AppToast.show(
        context,
        message: 'Couldn’t add the suggestion to your diary. Try again.',
        type: AppToastType.error,
      );
    }
  }

  void _finishSave() {
    setState(() {
      _savingSuggestionId = null;
      _stateAtSaveStart = null;
    });
  }

  /// Home's suggestion targets one meal slot ("For dinner", "Smart snack"…).
  static String _suggestionSlot(MealSuggestion suggestion) {
    final tag = suggestion.tag.toLowerCase();
    if (tag.contains('breakfast')) return 'Breakfast';
    if (tag.contains('lunch')) return 'Lunch';
    if (tag.contains('dinner')) return 'Dinner';
    if (tag.contains('snack')) return 'Snack';
    return MealDraft.inferCategoryForTime(DateTime.now());
  }

  /// The AI suggestion is shown only on today, under the slot it was made
  /// for, while that slot has nothing logged.
  MealSuggestion? _suggestionFor(String category, List<LoggedMeal> slotMeals) {
    if (!_isToday || slotMeals.isNotEmpty) return null;
    MealSuggestion? suggestion;
    try {
      suggestion = BlocProvider.of<HomeBloc>(
        context,
        listen: true,
      ).state.dashboard?.suggestion;
    } catch (_) {
      return null;
    }
    if (suggestion == null || _suggestionSlot(suggestion) != category) {
      return null;
    }
    return suggestion;
  }

  DiaryIntake _intakeFor(List<LoggedMeal> eaten) {
    var goalCalories = 2000;
    var goalProtein = 120;
    var goalCarbs = 220;
    var goalFat = 65;
    try {
      final targets = BlocProvider.of<OnboardingBloc>(
        context,
        listen: true,
      ).state.targets;
      goalCalories = targets.calories;
      goalProtein = targets.proteinGrams;
      goalCarbs = targets.carbsGrams;
      goalFat = targets.fatGrams;
    } catch (_) {}

    var calories = 0;
    var protein = 0;
    var carbs = 0;
    var fat = 0;
    for (final meal in eaten) {
      calories += meal.nutrition.calories;
      protein += meal.nutrition.proteinGrams;
      carbs += meal.nutrition.carbsGrams;
      fat += meal.nutrition.fatGrams;
    }
    return DiaryIntake(
      consumedCalories: calories,
      goalCalories: goalCalories,
      protein: protein,
      proteinGoal: goalProtein,
      carbs: carbs,
      carbsGoal: goalCarbs,
      fat: fat,
      fatGoal: goalFat,
    );
  }

  String _statusLabel(LoggedMeal meal) {
    final status = meal.isEaten ? 'Eaten' : 'Planned';
    final time = meal.loggedAt != null
        ? _timeFormat.format(meal.loggedAt!)
        : meal.timeLabel;
    return time.isEmpty ? status : '$status · $time';
  }

  String _footnote(int eatenCount) {
    if (eatenCount == 0) {
      return 'Nothing eaten is logged for this day yet. Planned and saved '
          'recipes are not counted.';
    }
    final entries = eatenCount == 1 ? 'entry' : 'entries';
    return 'Daily totals are estimates from your $eatenCount eaten $entries. '
        'Planned and saved recipes are excluded.';
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppSystemUi.greenHeader,
      child: AppOverlayScaffold(
        // The Diary is the second section of the Meals tab (owner request,
        // 2026-12-03), so it has the tab's header and navigation.
        header: const MealPlanTabHeader(
          title: 'Your food diary',
          subtitle: 'A little more clarity, meal by meal.',
        ),
        foregrounds: [
          Positioned(
            left: AppResponsive.value(context, 14),
            right: AppResponsive.value(context, 14),
            bottom: AppFloatingNavigationBar.bottomOffset(context),
            child: AppFloatingNavigationBar(
              selectedIndex: 1,
              onSelected: (index) {
                switch (index) {
                  case 0:
                    context.go('/home');
                  case 2:
                    context.go('/discover');
                  case 3:
                    context.go('/progress');
                  case 4:
                    context.go('/profile');
                }
              },
            ),
          ),
        ],
        body: BlocConsumer<MealsBloc, MealsState>(
          listenWhen: _listenForSaveResult,
          listener: _onMealsChanged,
          builder: (context, state) {
            final dayMeals = state.meals
                .where(
                  (meal) =>
                      meal.dateKey == _selectedDateIso &&
                      !_deletingIds.contains(meal.id),
                )
                .toList(growable: false);
            final eaten = dayMeals
                .where((meal) => meal.isEaten)
                .toList(growable: false);
            return _buildContent(context, dayMeals, eaten);
          },
        ),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    List<LoggedMeal> dayMeals,
    List<LoggedMeal> eaten,
  ) {
    final side = AppResponsive.value(context, 20);
    final sectionGap = SizedBox(height: AppResponsive.value(context, 24));
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        side,
        AppOverlayScaffold.contentTop(context, MealPlanTabHeader.height) +
            AppResponsive.value(context, 19),
        side,
        AppFloatingNavigationBar.bottomOffset(context) +
            AppResponsive.value(context, 96),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSegmentedTabs(
            labels: const ['Plan', 'Diary'],
            selected: 1,
            onSelected: (_) => _openPlan(),
          ),
          SizedBox(height: AppResponsive.value(context, 8)),
          Text(
            'Everything you ate: scans, added food, and ticked plan meals.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.mutedGreen,
              fontSize: AppResponsive.font(context, 12.5),
              height: 1.35,
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 14)),
          AppDateSwitcher(
            date: _selectedDate,
            isToday: _isToday,
            onPrevious: () => _changeDay(-1),
            onNext: () => _changeDay(1),
          ),
          SizedBox(height: AppResponsive.value(context, 16)),
          DiaryIntakeCard(intake: _intakeFor(eaten)),
          for (final slot in _slots) ...[
            sectionGap,
            ..._buildSlot(context, slot, dayMeals),
          ],
          sectionGap,
          DiaryFootnote(text: _footnote(eaten.length)),
        ],
      ),
    );
  }

  List<Widget> _buildSlot(
    BuildContext context,
    _DiarySlot slot,
    List<LoggedMeal> dayMeals,
  ) {
    final meals = dayMeals
        .where(
          (meal) => meal.category.toLowerCase() == slot.category.toLowerCase(),
        )
        .toList(growable: false);
    final gap = SizedBox(height: AppResponsive.value(context, 12));
    final widgets = <Widget>[
      DiarySectionHeader(
        title: slot.title,
        onAdd: () => _openAddFood(slot.category),
      ),
      SizedBox(height: AppResponsive.value(context, 4)),
    ];

    if (meals.isEmpty) {
      final suggestion = _suggestionFor(slot.category, meals);
      final slotName = slot.title.toLowerCase();
      widgets.add(
        DiaryEmptySlot(
          title: 'No $slotName logged yet',
          message: suggestion != null
              ? 'Add what you ate, or confirm a planned meal below.'
              : 'Tap to add what you ate.',
          onAdd: () => _openAddFood(slot.category),
        ),
      );
      if (suggestion != null) {
        final suggestionId = _suggestionId(slot.category);
        widgets
          ..add(gap)
          ..add(
            AppMealSuggestionCard(
              label: 'Suggested for you',
              title: suggestion.title,
              description: suggestion.description,
              tag: suggestion.tag,
              imageUrl: suggestion.imageUrl,
              calories: suggestion.calories,
              proteinGrams: suggestion.proteinGrams,
              carbsGrams: suggestion.carbsGrams,
              fatGrams: suggestion.fatGrams,
              onTap: () => _openSuggestion(suggestion),
              onAddToDiary: _savingSuggestionId == suggestionId
                  ? null
                  : () => _addSuggestion(suggestion, slot.category),
            ),
          );
      }
      return widgets;
    }

    for (var i = 0; i < meals.length; i++) {
      final meal = meals[i];
      if (i > 0) widgets.add(gap);
      widgets.add(
        // One rounded clip for the card and the red background, so both
        // keep the card's shape while swiping (owner report, 2026-12-03).
        ClipRRect(
          borderRadius: DiaryMealCard.borderRadius(context),
          child: Dismissible(
            key: ValueKey('diary-meal-${meal.id}'),
            direction: DismissDirection.endToStart,
            background: const DiaryDeleteBackground(),
            onDismissed: (_) => _deleteMeal(meal),
            child: DiaryMealCard(
              onDelete: () => _deleteMeal(meal),
              name: meal.name,
              statusLabel: _statusLabel(meal),
              calories: meal.nutrition.calories,
              proteinGrams: meal.nutrition.proteinGrams,
              carbsGrams: meal.nutrition.carbsGrams,
              fatGrams: meal.nutrition.fatGrams,
              imageUrl: meal.imageUrl,
              fallbackIcon: slot.icon,
              color: slot.color,
              onTap: () => _openMeal(meal),
            ),
          ),
        ),
      );
    }
    return widgets;
  }
}
