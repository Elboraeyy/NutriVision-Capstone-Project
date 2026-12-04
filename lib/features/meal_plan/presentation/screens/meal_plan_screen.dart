import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/widgets/app_floating_navigation_bar.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../../../core/widgets/app_segmented_tabs.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../meals/domain/entities/logged_meal.dart';
import '../../../meals/presentation/bloc/meals_bloc.dart';
import '../../../../core/widgets/app_date_switcher.dart';
import '../../../../core/widgets/app_primary_pill_button.dart';
import '../../domain/entities/daily_meal_plan.dart';
import '../../domain/entities/planned_meal.dart';
import '../bloc/meal_plan_bloc.dart';
import '../widgets/meal_plan_widgets.dart';
import '../widgets/planned_meal_preview.dart';
import '../../../../core/utils/calendar_days.dart';
import '../../../../core/widgets/app_motion.dart';

/// Meal Plan tab (Figma "Meal Plan", 206:5249).
class MealPlanScreen extends StatefulWidget {
  const MealPlanScreen({super.key});

  @override
  State<MealPlanScreen> createState() => _MealPlanScreenState();
}

class _MealPlanScreenState extends State<MealPlanScreen> {
  /// Planned meal being logged or unlogged and the meals state when that
  /// started; non-null while the change is in flight, which disables the
  /// check buttons.
  String? _loggingMealId;
  String? _loggingTitle;
  MealsState? _stateAtLogStart;

  /// Diary entry being removed when the in-flight change is an unlog.
  String? _unloggingEntryId;

  MealsBloc? _maybeMealsBloc() {
    try {
      return context.read<MealsBloc>();
    } catch (_) {
      return null;
    }
  }

  void _logPlannedMeal(DailyMealPlan plan, PlannedMeal meal) {
    final mealsBloc = _maybeMealsBloc();
    if (mealsBloc == null) {
      AppToast.show(
        context,
        message: 'Open Meal Diary to log meals directly.',
        type: AppToastType.info,
      );
      return;
    }

    final loggedMeal = plannedMealAsLoggedMeal(plan, meal, eaten: true);
    setState(() {
      _loggingMealId = meal.id;
      _loggingTitle = meal.title;
      _stateAtLogStart = mealsBloc.state;
    });
    mealsBloc.add(MealSaveRequested(loggedMeal));
  }

  /// Second tap on a logged meal's check: removes the diary entry that marks
  /// it as eaten; the plan's logged status refreshes from the diary.
  void _unlogPlannedMeal(DailyMealPlan plan, PlannedMeal meal) {
    final mealsBloc = _maybeMealsBloc();
    final entry = _diaryEntryFor(plan, meal);
    if (mealsBloc == null || entry == null) {
      AppToast.show(
        context,
        message: 'Open Meal Diary to remove "${meal.title}".',
        type: AppToastType.info,
      );
      return;
    }
    setState(() {
      _loggingMealId = meal.id;
      _loggingTitle = meal.title;
      _stateAtLogStart = mealsBloc.state;
      _unloggingEntryId = entry.id;
    });
    mealsBloc.add(MealDeleteRequested(entry.id));
  }

  void _toggleLogged(DailyMealPlan plan, PlannedMeal meal) => meal.isLogged
      ? _unlogPlannedMeal(plan, meal)
      : _logPlannedMeal(plan, meal);

  /// The diary entry that logged [meal] on [plan]'s day, using the same
  /// matching rules as the plan's logged status.
  LoggedMeal? _diaryEntryFor(DailyMealPlan plan, PlannedMeal meal) {
    final meals = _maybeMealsBloc()?.state.meals ?? const <LoggedMeal>[];
    LoggedMeal? byRecipe;
    LoggedMeal? byName;
    for (final log in meals) {
      if (!log.isEaten ||
          !DateUtils.isSameDay(log.effectiveLoggedAt, plan.date)) {
        continue;
      }
      if (log.plannedMealId != null && log.plannedMealId == meal.id) return log;
      if (meal.recipeId != null && log.recipeId == meal.recipeId) {
        byRecipe ??= log;
      }
      if (log.name.toLowerCase() == meal.title.toLowerCase()) byName ??= log;
    }
    return byRecipe ?? byName;
  }

  /// Logged meals open their diary entry; planned ones open a read-only view.
  void _openMealDetails(DailyMealPlan plan, PlannedMeal meal) {
    final router = GoRouter.maybeOf(context);
    if (router == null) return;
    final entry = meal.isLogged ? _diaryEntryFor(plan, meal) : null;
    if (entry != null) {
      _maybeMealsBloc()?.add(MealSelected(entry.id));
      router.pushNamed('meal-details', queryParameters: {'id': entry.id});
      return;
    }
    router.pushNamed(
      'meal-details',
      queryParameters: const {'mode': 'planned'},
      extra: plannedMealAsLoggedMeal(plan, meal, eaten: false),
    );
  }

  Future<void> _pickDate(DateTime current) async {
    final picked = await showMealPlanDatePicker(context, initialDate: current);
    if (picked == null || !mounted) return;
    if (!DateUtils.isSameDay(picked, current)) _changeDate(picked);
  }

  /// Only states emitted after logging started are of interest.
  bool _listenForLogResult(MealsState previous, MealsState current) =>
      _loggingMealId != null && !identical(current, _stateAtLogStart);

  void _onMealsChanged(BuildContext context, MealsState state) {
    final mealId = _loggingMealId;
    final start = _stateAtLogStart;
    if (mealId == null || start == null) return;
    final title = _loggingTitle ?? 'meal';
    final unloggingId = _unloggingEntryId;
    if (unloggingId != null) {
      final removed =
          state.deleteCounter > start.deleteCounter &&
          state.lastDeletedMeal?.id == unloggingId;
      if (removed) {
        _finishLogging();
        AppToast.show(
          context,
          message: 'Removed "$title" from your diary.',
          type: AppToastType.info,
        );
      } else if (state.status == MealsStatus.failure) {
        _finishLogging();
        AppToast.show(
          context,
          message: 'Couldn’t update "$title". Try again.',
          type: AppToastType.error,
        );
      }
      return;
    }
    final saved =
        state.saveCounter > start.saveCounter &&
        state.lastSavedMeal?.plannedMealId == mealId;
    if (saved) {
      _finishLogging();
      AppToast.show(
        context,
        message: 'Logged "$title" from your plan.',
        type: AppToastType.success,
      );
    } else if (state.status == MealsStatus.failure) {
      _finishLogging();
      AppToast.show(
        context,
        message: 'Couldn’t log "$title". Try again.',
        type: AppToastType.error,
      );
    }
  }

  void _finishLogging() => setState(() {
    _loggingMealId = null;
    _loggingTitle = null;
    _stateAtLogStart = null;
    _unloggingEntryId = null;
  });

  void _push(String name) => GoRouter.maybeOf(context)?.pushNamed(name);

  /// "Diary" in the Meals tab: everything eaten on the same day.
  void _openDiary(DateTime date) => GoRouter.maybeOf(context)?.goNamed(
    'food-diary',
    queryParameters: {'date': DateFormat('yyyy-MM-dd').format(date)},
  );

  /// Copies the shown day to the next days the user picks.
  Future<void> _copyDay(DateTime date) async {
    final bloc = context.read<MealPlanBloc>();
    final days = await showCopyPlanDaySheet(context);
    if (days == null || !mounted) return;
    bloc.add(MealPlanDayCopied(from: date, days: days));
  }

  void _changeDate(DateTime date) =>
      context.read<MealPlanBloc>().add(MealPlanDateChanged(date));

  @override
  Widget build(BuildContext context) {
    final mealsBloc = _maybeMealsBloc();
    final screen = BlocConsumer<MealPlanBloc, MealPlanState>(
      listenWhen: (previous, current) =>
          previous.errorMessage != current.errorMessage ||
          previous.feedbackMessage != current.feedbackMessage,
      listener: (context, state) {
        if (state.errorMessage != null) {
          AppToast.show(
            context,
            message: state.errorMessage!,
            type: AppToastType.error,
          );
        } else if (state.feedbackMessage != null) {
          AppToast.show(
            context,
            message: state.feedbackMessage!,
            type: AppToastType.success,
          );
        }
      },
      builder: (context, state) => AppOverlayScaffold(
        header: const MealPlanTabHeader(),
        body: _buildBody(context, state),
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
      ),
    );
    if (mealsBloc == null) return screen;
    return BlocListener<MealsBloc, MealsState>(
      bloc: mealsBloc,
      listenWhen: _listenForLogResult,
      listener: _onMealsChanged,
      child: screen,
    );
  }

  Widget _buildBody(BuildContext context, MealPlanState state) {
    double v(double base) => AppResponsive.value(context, base);
    final plan = state.activePlan;
    final selectedDate = plan?.date ?? state.selectedDate;
    final today = DateUtils.dateOnly(DateTime.now());
    final logging = _loggingMealId != null;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        v(20),
        AppOverlayScaffold.contentTop(context, MealPlanTabHeader.height) +
            v(19),
        v(20),
        AppFloatingNavigationBar.bottomOffset(context) + v(96),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: AppEntrance.list([
          AppSegmentedTabs(
            labels: const ['Plan', 'Diary'],
            selected: 0,
            onSelected: (_) => _openDiary(selectedDate),
          ),
          SizedBox(height: v(14)),
          AppDateSwitcher(
            date: selectedDate,
            isToday: DateUtils.isSameDay(selectedDate, today),
            onPrevious: () =>
                _changeDate(CalendarDays.add(state.selectedDate, -1)),
            onNext: () => _changeDate(CalendarDays.add(state.selectedDate, 1)),
            onDateTap: () => _pickDate(selectedDate),
          ),
          SizedBox(height: v(21)),
          AppPrimaryPillButton(
            label: 'Generate plan',
            icon: Icons.arrow_outward_rounded,
            onPressed: () => _push('ai-plan-generate'),
          ),
          SizedBox(height: v(10)),
          Text(
            'What you plan to eat. Tick a meal when you eat it, and it is '
            'added to your Diary.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.mutedGreen,
              fontSize: AppResponsive.font(context, 12.5),
              height: 1.35,
            ),
          ),
          SizedBox(height: v(21)),
          if (plan == null)
            Padding(
              padding: EdgeInsets.all(v(32)),
              child: const Center(
                child: CircularProgressIndicator(color: AppColors.green),
              ),
            )
          else ...[
            PlannedNutritionCard(nutrition: plan.nutrition),
            SizedBox(height: v(12)),
            MealPlanDayHeader(
              title: DateFormat('EEEE, MMM d').format(plan.date),
              summary: plan.effectiveStatusNote,
              onEditPlan: () => _push('edit-meal-plan'),
              onCopyDay: plan.meals.isEmpty ? null : () => _copyDay(plan.date),
            ),
            SizedBox(height: v(12)),
            if (plan.meals.isEmpty)
              const MealPlanEmptyDay()
            else
              for (var i = 0; i < plan.meals.length; i++) ...[
                if (i > 0) SizedBox(height: v(10)),
                PlannedMealRow(
                  meal: plan.meals[i],
                  color: plannedMealCardColor,
                  onTap: () => _openMealDetails(plan, plan.meals[i]),
                  onLogMeal: logging
                      ? null
                      : () => _toggleLogged(plan, plan.meals[i]),
                ),
              ],
          ],
        ]),
      ),
    );
  }
}
