import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../onboarding/presentation/bloc/onboarding_bloc.dart';
import '../../domain/entities/logged_meal.dart';
import '../bloc/meals_bloc.dart';

/// Shows Figma `NutriVision · Meal saved confirmation` (`185:3996`) modal sheet
/// with the logged meal summary and updated daily calorie/macro totals.
Future<void> showMealSavedConfirmation(
  BuildContext context, {
  required LoggedMeal savedMeal,
}) async {
  var goalCal = 2000;
  try {
    goalCal = BlocProvider.of<OnboardingBloc>(
      context,
      listen: false,
    ).state.targets.calories;
  } catch (_) {}

  var consumedCal = savedMeal.nutrition.calories;
  var consumedP = savedMeal.nutrition.proteinGrams;
  var consumedC = savedMeal.nutrition.carbsGrams;
  var consumedF = savedMeal.nutrition.fatGrams;

  try {
    final todayMeals = BlocProvider.of<MealsBloc>(
      context,
      listen: false,
    ).state.todayMeals;
    if (todayMeals.isNotEmpty) {
      consumedCal = 0;
      consumedP = 0;
      consumedC = 0;
      consumedF = 0;
      var includesSaved = false;
      for (final meal in todayMeals) {
        if (!meal.isEaten) continue;
        if (meal.id == savedMeal.id) includesSaved = true;
        consumedCal += meal.nutrition.calories;
        consumedP += meal.nutrition.proteinGrams;
        consumedC += meal.nutrition.carbsGrams;
        consumedF += meal.nutrition.fatGrams;
      }
      if (!includesSaved) {
        consumedCal += savedMeal.nutrition.calories;
        consumedP += savedMeal.nutrition.proteinGrams;
        consumedC += savedMeal.nutrition.carbsGrams;
        consumedF += savedMeal.nutrition.fatGrams;
      }
    }
  } catch (_) {}

  final remainingCal = goalCal > consumedCal ? goalCal - consumedCal : 0;
  final progress = goalCal > 0 ? (consumedCal / goalCal).clamp(0.0, 1.0) : 0.0;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.cream,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (sheetCtx) {
      return SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            AppResponsive.value(sheetCtx, 20),
            AppResponsive.value(sheetCtx, 12),
            AppResponsive.value(sheetCtx, 20),
            AppResponsive.value(sheetCtx, 24),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: EdgeInsets.only(
                    bottom: AppResponsive.value(sheetCtx, 16),
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.borderGreen,
                    borderRadius: BorderRadius.circular(100),
                  ),
                ),
              ),
              Row(
                children: [
                  Container(
                    width: AppResponsive.value(sheetCtx, 40),
                    height: AppResponsive.value(sheetCtx, 40),
                    decoration: const BoxDecoration(
                      color: AppColors.green,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check_rounded,
                      color: AppColors.lime,
                    ),
                  ),
                  SizedBox(width: AppResponsive.value(sheetCtx, 12)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Meal logged',
                          style: TextStyle(
                            color: AppColors.darkGreen,
                            fontSize: AppResponsive.font(sheetCtx, 17),
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Saved to your ${savedMeal.category} diary',
                          style: TextStyle(
                            color: AppColors.mutedGreen,
                            fontSize: AppResponsive.font(sheetCtx, 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              SizedBox(height: AppResponsive.value(sheetCtx, 14)),
              // Logged meal summary card
              Container(
                padding: EdgeInsets.all(AppResponsive.value(sheetCtx, 12)),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.softGreen),
                ),
                child: Row(
                  children: [
                    Container(
                      width: AppResponsive.value(sheetCtx, 52),
                      height: AppResponsive.value(sheetCtx, 52),
                      decoration: BoxDecoration(
                        color: AppColors.softGreen,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.restaurant_rounded,
                        color: AppColors.green,
                      ),
                    ),
                    SizedBox(width: AppResponsive.value(sheetCtx, 12)),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            savedMeal.name,
                            style: TextStyle(
                              color: AppColors.darkGreen,
                              fontSize: AppResponsive.font(sheetCtx, 14.5),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          SizedBox(height: AppResponsive.value(sheetCtx, 3)),
                          Text(
                            '${savedMeal.nutrition.calories} kcal · '
                            '${savedMeal.nutrition.protein} P · '
                            '${savedMeal.nutrition.carbs} C · '
                            '${savedMeal.nutrition.fat} F',
                            style: TextStyle(
                              color: AppColors.mutedGreen,
                              fontSize: AppResponsive.font(sheetCtx, 11.5),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: AppResponsive.value(sheetCtx, 12)),
              // Updated day totals card
              Container(
                padding: EdgeInsets.all(AppResponsive.value(sheetCtx, 14)),
                decoration: BoxDecoration(
                  color: AppColors.softGreen,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            'Day totals',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.darkGreen,
                              fontSize: AppResponsive.font(sheetCtx, 12),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        SizedBox(width: AppResponsive.value(sheetCtx, 8)),
                        Flexible(
                          child: Text(
                            '$remainingCal kcal remaining',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              color: AppColors.green,
                              fontSize: AppResponsive.font(sheetCtx, 11.5),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: AppResponsive.value(sheetCtx, 8)),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(
                            '$consumedCal kcal',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.darkGreen,
                              fontSize: AppResponsive.font(sheetCtx, 22),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        SizedBox(width: AppResponsive.value(sheetCtx, 8)),
                        Flexible(
                          child: Wrap(
                            alignment: WrapAlignment.end,
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              _MacroTag('P ${consumedP}g', Colors.white),
                              _MacroTag('C ${consumedC}g', AppColors.yellow),
                              _MacroTag('F ${consumedF}g', AppColors.peach),
                            ],
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: AppResponsive.value(sheetCtx, 8)),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(100),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 6,
                        backgroundColor: Colors.white,
                        valueColor: const AlwaysStoppedAnimation(
                          AppColors.green,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: AppResponsive.value(sheetCtx, 10)),
              Row(
                children: [
                  const Icon(
                    Icons.check_circle_outline_rounded,
                    color: AppColors.darkGreen,
                    size: 16,
                  ),
                  SizedBox(width: AppResponsive.value(sheetCtx, 6)),
                  Expanded(
                    child: Text(
                      'Home, Food Diary, Meal Plan & Progress updated.',
                      style: TextStyle(
                        color: AppColors.mutedGreen,
                        fontSize: AppResponsive.font(sheetCtx, 11.5),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: AppResponsive.value(sheetCtx, 16)),
              SizedBox(
                height: AppResponsive.value(sheetCtx, 48),
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(sheetCtx).pop();
                    final router = GoRouter.maybeOf(context);
                    router?.goNamed('food-diary');
                  },
                  icon: const Icon(Icons.book_outlined, size: 18),
                  label: const Text(
                    'Open Food Diary',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.green,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: const StadiumBorder(),
                  ),
                ),
              ),
              SizedBox(height: AppResponsive.value(sheetCtx, 10)),
              SizedBox(
                height: AppResponsive.value(sheetCtx, 46),
                child: OutlinedButton(
                  onPressed: () {
                    Navigator.of(sheetCtx).pop();
                    final router = GoRouter.maybeOf(context);
                    router?.go('/home');
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.darkGreen,
                    side: const BorderSide(color: AppColors.borderGreen),
                    shape: const StadiumBorder(),
                  ),
                  child: const Text(
                    'Back to Home',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _MacroTag extends StatelessWidget {
  const _MacroTag(this.label, this.color);

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: AppColors.darkGreen,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
