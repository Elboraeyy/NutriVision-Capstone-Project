import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/widgets/app_floating_navigation_bar.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../meals/domain/entities/logged_meal.dart';
import '../../../meals/domain/entities/meal_food_item.dart';
import '../../../meals/domain/entities/meal_nutrition.dart';
import '../../../meals/presentation/bloc/meals_bloc.dart';
import '../../domain/entities/daily_meal_plan.dart';
import '../../domain/entities/planned_meal.dart';
import '../bloc/meal_plan_bloc.dart';
import '../widgets/meal_plan_widgets.dart';

/// Weekly Meal Plan overview & day selector (Figma node 185:4877).
class WeeklyMealPlanScreen extends StatefulWidget {
  const WeeklyMealPlanScreen({super.key});

  @override
  State<WeeklyMealPlanScreen> createState() => _WeeklyMealPlanScreenState();
}

class _WeeklyMealPlanScreenState extends State<WeeklyMealPlanScreen> {
  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  late DateTime _weekStart;
  late DateTime _selectedDay;

  @override
  void initState() {
    super.initState();
    final initialSelected = context.read<MealPlanBloc>().state.selectedDate;
    _selectedDay = DateTime(
      initialSelected.year,
      initialSelected.month,
      initialSelected.day,
    );
    _weekStart = _mondayOf(_selectedDay);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<MealPlanBloc>().add(MealPlanWeekRequested(_weekStart));
      }
    });
  }

  DateTime _mondayOf(DateTime date) {
    final normalized = DateTime(date.year, date.month, date.day);
    return normalized.subtract(Duration(days: normalized.weekday - 1));
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  String _formatWeekRange(DateTime start) {
    final end = start.add(const Duration(days: 6));
    final startLabel = '${_months[start.month - 1]} ${start.day}';
    final endLabel = start.month == end.month
        ? '${end.day}'
        : '${_months[end.month - 1]} ${end.day}';
    return '$startLabel - $endLabel';
  }

  void _shiftWeek(int deltaWeeks) {
    final nextStart = _weekStart.add(Duration(days: deltaWeeks * 7));
    final dayOffset = _selectedDay.difference(_weekStart).inDays.clamp(0, 6);
    final nextSelected = nextStart.add(Duration(days: dayOffset));
    setState(() {
      _weekStart = nextStart;
      _selectedDay = nextSelected;
    });
    final bloc = context.read<MealPlanBloc>();
    bloc.add(MealPlanWeekRequested(nextStart));
    bloc.add(MealPlanDateChanged(nextSelected));
  }

  void _selectDay(DateTime day) {
    setState(() => _selectedDay = day);
    context.read<MealPlanBloc>().add(MealPlanDateChanged(day));
  }

  void _logPlannedMeal(
    BuildContext context,
    DailyMealPlan plan,
    PlannedMeal meal,
  ) {
    MealsBloc? mealsBloc;
    try {
      mealsBloc = context.read<MealsBloc>();
    } catch (_) {
      mealsBloc = null;
    }
    if (mealsBloc == null) {
      AppToast.show(
        context,
        message: 'Meal diary is initializing. Please try again.',
        type: AppToastType.info,
      );
      return;
    }

    final now = DateTime.now();
    final loggedDate = plan.isToday
        ? now
        : DateTime(plan.date.year, plan.date.month, plan.date.day, 12, 0);

    final loggedMeal = LoggedMeal(
      id: 'planned_log_${meal.id}_${loggedDate.millisecondsSinceEpoch}',
      name: meal.title,
      category: meal.type,
      timeLabel: plan.isToday
          ? 'Today · ${meal.time}'
          : '${plan.formattedDate.split(',').first} · ${meal.time}',
      servingLabel: '1 planned serving',
      imageUrl: meal.imageUrl,
      nutrition: MealNutrition.fromTotals(
        calories: meal.calories,
        proteinGrams: meal.proteinGrams,
        carbsGrams: meal.carbsGrams,
        fatGrams: meal.fatGrams,
      ),
      foods: [
        MealFoodItem(
          name: meal.title,
          amount: '1',
          unit: 'serving',
          caloriesPer100g: meal.calories.toDouble(),
          proteinPer100g: meal.proteinGrams.toDouble(),
          carbsPer100g: meal.carbsGrams.toDouble(),
          fatPer100g: meal.fatGrams.toDouble(),
          gramsPerServing: 100,
        ),
      ],
      loggedAt: loggedDate,
      recipeId: meal.recipeId,
      plannedMealId: meal.id,
    );

    mealsBloc.add(MealSaveRequested(loggedMeal));
    AppToast.show(
      context,
      message: 'Logged "${meal.title}" from your weekly plan.',
      type: AppToastType.success,
    );
  }

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final isCurrentWeek = _sameDay(_weekStart, _mondayOf(today));
    final headerHeight = AppOverlayScaffold.contentTop(
      context,
      AppResponsive.standardHeaderHeight,
    );

    return BlocBuilder<MealPlanBloc, MealPlanState>(
      builder: (context, state) {
        final days = List<DateTime>.generate(
          7,
          (i) => _weekStart.add(Duration(days: i)),
          growable: false,
        );
        final selectedPlan =
            state.weekPlans[MealPlanState.dateKey(_selectedDay)] ??
            state.activePlan;

        return AppOverlayScaffold(
          header: MealSubHeader(
            title: 'Weekly Meal Plan',
            subtitle: '7-day calorie & meal overview across your week.',
            onBack: () => context.pop(),
          ),
          body: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              AppResponsive.value(context, 20),
              headerHeight + AppResponsive.value(context, 16),
              AppResponsive.value(context, 20),
              AppResponsive.value(context, 115),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Week navigation switcher
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: AppResponsive.value(context, 8),
                    vertical: AppResponsive.value(context, 6),
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(100),
                    border: Border.all(color: const Color(0xFFDCE4D2)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        onPressed: () => _shiftWeek(-1),
                        icon: const Icon(
                          Icons.chevron_left_rounded,
                          color: AppColors.darkGreen,
                        ),
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              _formatWeekRange(_weekStart),
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppColors.darkGreen,
                                fontSize: AppResponsive.font(context, 15),
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if (isCurrentWeek)
                              Text(
                                'This week',
                                style: TextStyle(
                                  color: AppColors.green,
                                  fontSize: AppResponsive.font(context, 11),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => _shiftWeek(1),
                        icon: const Icon(
                          Icons.chevron_right_rounded,
                          color: AppColors.darkGreen,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: AppResponsive.value(context, 14)),

                // 7-day strip
                Row(
                  children: List.generate(days.length, (i) {
                    final day = days[i];
                    final isSelected = _sameDay(day, _selectedDay);
                    final isToday = _sameDay(day, today);
                    final dayPlan = state.weekPlans[MealPlanState.dateKey(day)];
                    final loggedAny =
                        dayPlan?.meals.any((m) => m.isLogged) ?? false;

                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: AppResponsive.value(context, 2.5),
                        ),
                        child: InkWell(
                          onTap: () => _selectDay(day),
                          borderRadius: BorderRadius.circular(16),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: EdgeInsets.symmetric(
                              vertical: AppResponsive.value(context, 10),
                              horizontal: AppResponsive.value(context, 4),
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.green
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: isSelected
                                    ? AppColors.green
                                    : (isToday
                                          ? AppColors.lime
                                          : const Color(0xFFDCE4D2)),
                                width: isToday && !isSelected ? 2 : 1,
                              ),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  _weekdays[i],
                                  style: TextStyle(
                                    color: isSelected
                                        ? Colors.white.withValues(alpha: 0.85)
                                        : AppColors.mutedGreen,
                                    fontSize: AppResponsive.font(context, 10),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                SizedBox(
                                  height: AppResponsive.value(context, 3),
                                ),
                                Text(
                                  '${day.day}',
                                  style: TextStyle(
                                    color: isSelected
                                        ? Colors.white
                                        : AppColors.darkGreen,
                                    fontSize: AppResponsive.font(context, 14),
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                SizedBox(
                                  height: AppResponsive.value(context, 4),
                                ),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    dayPlan == null
                                        ? '--'
                                        : '${dayPlan.nutrition.calories}',
                                    style: TextStyle(
                                      color: isSelected
                                          ? AppColors.lime
                                          : AppColors.green,
                                      fontSize: AppResponsive.font(
                                        context,
                                        9.5,
                                      ),
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  height: AppResponsive.value(context, 3),
                                ),
                                Container(
                                  width: 5,
                                  height: 5,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: loggedAny
                                        ? (isSelected
                                              ? AppColors.lime
                                              : AppColors.green)
                                        : Colors.transparent,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
                SizedBox(height: AppResponsive.value(context, 16)),

                // Generate 7-day AI plan button
                SizedBox(
                  width: double.infinity,
                  height: AppResponsive.value(context, 50),
                  child: ElevatedButton.icon(
                    onPressed: () {
                      context.pushNamed(
                        'ai-plan-generate',
                        queryParameters: {'days': '7'},
                      );
                    },
                    icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                    label: Text(
                      'Generate AI plan for week',
                      style: TextStyle(
                        fontSize: AppResponsive.font(context, 14),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.darkGreen,
                      foregroundColor: AppColors.lime,
                      elevation: 0,
                      shape: const StadiumBorder(),
                    ),
                  ),
                ),
                SizedBox(height: AppResponsive.value(context, 18)),

                if (state.isLoadingWeek && selectedPlan == null)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: CircularProgressIndicator(color: AppColors.green),
                    ),
                  )
                else if (selectedPlan != null) ...[
                  PlannedNutritionCard(nutrition: selectedPlan.nutrition),
                  SizedBox(height: AppResponsive.value(context, 22)),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Selected day · ${selectedPlan.formattedDate}',
                              style: TextStyle(
                                color: AppColors.darkGreen,
                                fontSize: AppResponsive.font(context, 16),
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            SizedBox(height: AppResponsive.value(context, 2)),
                            Text(
                              selectedPlan.effectiveStatusNote,
                              style: TextStyle(
                                color: AppColors.mutedGreen,
                                fontSize: AppResponsive.font(context, 12),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: AppResponsive.value(context, 12)),
                  ...selectedPlan.meals.map((meal) {
                    return PlannedMealCard(
                      meal: meal,
                      onTap: () {
                        context.read<MealPlanBloc>().add(
                          MealPlanDateChanged(_selectedDay),
                        );
                        context.pushNamed('edit-meal-plan');
                      },
                      onLogMeal: meal.isLogged
                          ? null
                          : () => _logPlannedMeal(context, selectedPlan, meal),
                    );
                  }),
                  SizedBox(height: AppResponsive.value(context, 14)),
                  SizedBox(
                    width: double.infinity,
                    height: AppResponsive.value(context, 48),
                    child: OutlinedButton.icon(
                      onPressed: () {
                        context.read<MealPlanBloc>().add(
                          MealPlanDateChanged(_selectedDay),
                        );
                        context.pushNamed('edit-meal-plan');
                      },
                      icon: const Icon(Icons.edit_calendar_rounded, size: 18),
                      label: Text(
                        'Edit selected day',
                        style: TextStyle(
                          fontSize: AppResponsive.font(context, 14),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.green,
                        backgroundColor: Colors.white,
                        side: const BorderSide(
                          color: AppColors.green,
                          width: 1.4,
                        ),
                        shape: const StadiumBorder(),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          foreground: Positioned(
            left: AppResponsive.value(context, 14),
            right: AppResponsive.value(context, 14),
            bottom: AppFloatingNavigationBar.bottomOffset(context),
            child: AppFloatingNavigationBar(
              selectedIndex: 1,
              onSelected: (index) {
                switch (index) {
                  case 0:
                    context.go('/home');
                    break;
                  case 1:
                    context.go('/meal-plan');
                    break;
                  case 2:
                    context.go('/discover');
                    break;
                  case 3:
                    context.go('/progress');
                    break;
                  case 4:
                    context.go('/profile');
                    break;
                }
              },
            ),
          ),
        );
      },
    );
  }
}
