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

/// Main Meal Plan screen (Figma node 206:5249).
class MealPlanScreen extends StatelessWidget {
  const MealPlanScreen({super.key});

  void _logPlannedMeal(
    BuildContext context,
    DailyMealPlan plan,
    PlannedMeal meal,
  ) {
    MealsBloc? mealsBloc;
    try {
      mealsBloc = BlocProvider.of<MealsBloc>(context, listen: false);
    } catch (_) {
      mealsBloc = null;
    }

    if (mealsBloc == null) {
      AppToast.show(
        context,
        message: 'Open Meal Diary to log meals directly.',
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
      message: 'Logged "${meal.title}" from your plan.',
      type: AppToastType.success,
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<MealPlanBloc, MealPlanState>(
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
      builder: (context, state) {
        final plan = state.activePlan;
        final selectedDate = state.selectedDate;
        final headerHeight = AppOverlayScaffold.contentTop(
          context,
          AppResponsive.standardHeaderHeight,
        );
        final overlap = AppResponsive.value(context, 40);

        return AppOverlayScaffold(
          header: MealPlanHeader(
            dateText: plan?.formattedDate ?? 'Today',
            isToday: plan?.isToday ?? true,
            statusNote: plan?.effectiveStatusNote ?? 'Loading schedule...',
            onPreviousDate: () {
              final prev = selectedDate.subtract(const Duration(days: 1));
              context.read<MealPlanBloc>().add(MealPlanDateChanged(prev));
            },
            onNextDate: () {
              final next = selectedDate.add(const Duration(days: 1));
              context.read<MealPlanBloc>().add(MealPlanDateChanged(next));
            },
            onGeneratePlan: () {
              context.pushNamed('ai-plan-generate');
            },
          ),
          body: plan == null
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32.0),
                    child: CircularProgressIndicator(color: AppColors.green),
                  ),
                )
              : SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(
                    AppResponsive.value(context, 20),
                    headerHeight + AppResponsive.value(context, 255),
                    AppResponsive.value(context, 20),
                    AppResponsive.value(context, 110),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Weekly Meal Plan banner link
                      InkWell(
                        onTap: () => context.pushNamed('weekly-meal-plan'),
                        borderRadius: BorderRadius.circular(
                          AppResponsive.value(context, 18),
                        ),
                        child: Container(
                          width: double.infinity,
                          padding: EdgeInsets.symmetric(
                            horizontal: AppResponsive.value(context, 16),
                            vertical: AppResponsive.value(context, 13),
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(
                              AppResponsive.value(context, 18),
                            ),
                            border: Border.all(
                              color: const Color(0xFFDCE4D2),
                              width: 1.2,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: EdgeInsets.all(
                                  AppResponsive.value(context, 8),
                                ),
                                decoration: const BoxDecoration(
                                  color: AppColors.softGreen,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.calendar_view_week_rounded,
                                  color: AppColors.green,
                                  size: AppResponsive.value(context, 18),
                                ),
                              ),
                              SizedBox(width: AppResponsive.value(context, 12)),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Weekly Meal Plan',
                                      style: TextStyle(
                                        color: AppColors.darkGreen,
                                        fontSize: AppResponsive.font(
                                          context,
                                          14,
                                        ),
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    Text(
                                      'View all 7 days, compare totals & generate a weekly plan',
                                      style: TextStyle(
                                        color: AppColors.mutedGreen,
                                        fontSize: AppResponsive.font(
                                          context,
                                          11.5,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.arrow_forward_ios_rounded,
                                size: AppResponsive.value(context, 14),
                                color: AppColors.green,
                              ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(height: AppResponsive.value(context, 18)),
                      // Section header: Day's meals + Edit plan
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              "${plan.formattedDate.split(',').first}'s meals",
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppColors.darkGreen,
                                fontSize: AppResponsive.font(context, 18),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: () => context.pushNamed('edit-meal-plan'),
                            borderRadius: BorderRadius.circular(100),
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: AppResponsive.value(context, 8),
                                vertical: AppResponsive.value(context, 4),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Edit plan',
                                    style: TextStyle(
                                      color: AppColors.green,
                                      fontSize: AppResponsive.font(context, 13),
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  SizedBox(
                                    width: AppResponsive.value(context, 4),
                                  ),
                                  Icon(
                                    Icons.arrow_outward_rounded,
                                    size: AppResponsive.value(context, 14),
                                    color: AppColors.green,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: AppResponsive.value(context, 14)),
                      ...plan.meals.map((meal) {
                        return PlannedMealCard(
                          meal: meal,
                          onTap: () => context.pushNamed('edit-meal-plan'),
                          onLogMeal: meal.isLogged
                              ? null
                              : () => _logPlannedMeal(context, plan, meal),
                        );
                      }),
                      SizedBox(height: AppResponsive.value(context, 12)),
                      // Bottom encouragement banner
                      Container(
                        padding: EdgeInsets.all(
                          AppResponsive.value(context, 14),
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEDF0E1),
                          borderRadius: BorderRadius.circular(
                            AppResponsive.value(context, 16),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.tips_and_updates_rounded,
                              color: AppColors.green,
                              size: 20,
                            ),
                            SizedBox(width: AppResponsive.value(context, 10)),
                            Expanded(
                              child: Text(
                                'Tap "Log meal" when you eat a planned meal, or open "Generate plan" to tailor options around your goals and allergies.',
                                style: TextStyle(
                                  color: AppColors.darkGreen.withValues(
                                    alpha: 0.8,
                                  ),
                                  fontSize: AppResponsive.font(context, 11),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
          foregrounds: [
            if (plan != null)
              Positioned(
                top: headerHeight - overlap,
                left: AppResponsive.value(context, 20),
                right: AppResponsive.value(context, 20),
                child: PlannedNutritionCard(nutrition: plan.nutrition),
              ),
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
                      break;
                    case 1:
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
          ],
        );
      },
    );
  }
}
