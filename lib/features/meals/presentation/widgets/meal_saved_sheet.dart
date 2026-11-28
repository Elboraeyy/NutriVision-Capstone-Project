import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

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
  final loggedAt = savedMeal.loggedAt ?? DateTime.now();
  final dateTimeText =
      '${DateFormat('MMM d').format(loggedAt)} · ${savedMeal.category} · ${DateFormat('h:mm a').format(loggedAt)}';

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
            AppResponsive.value(sheetCtx, 22),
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
                    width: AppResponsive.value(sheetCtx, 38),
                    height: AppResponsive.value(sheetCtx, 38),
                    decoration: const BoxDecoration(
                      color: AppColors.lime,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check_rounded,
                      color: AppColors.darkGreen,
                      size: 20,
                    ),
                  ),
                  SizedBox(width: AppResponsive.value(sheetCtx, 12)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Meal saved to diary',
                          style: TextStyle(
                            color: AppColors.darkGreen,
                            fontSize: AppResponsive.font(sheetCtx, 17),
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: AppResponsive.value(sheetCtx, 2)),
                        Text(
                          dateTimeText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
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
              // Logged meal summary card (soft green surface matching Figma)
              Container(
                padding: EdgeInsets.all(AppResponsive.value(sheetCtx, 12)),
                decoration: BoxDecoration(
                  color: AppColors.softGreen.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: AppColors.borderGreen.withValues(alpha: 0.45),
                  ),
                ),
                child: Row(
                  children: [
                    _MealThumb(imageUrl: savedMeal.imageUrl),
                    SizedBox(width: AppResponsive.value(sheetCtx, 12)),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            savedMeal.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.darkGreen,
                              fontSize: AppResponsive.font(sheetCtx, 14.5),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          SizedBox(height: AppResponsive.value(sheetCtx, 3)),
                          Text(
                            '${savedMeal.nutrition.calories} kcal · '
                            '${savedMeal.nutrition.proteinGrams}P · '
                            '${savedMeal.nutrition.carbsGrams}C · '
                            '${savedMeal.nutrition.fatGrams}F',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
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
              // Dark green updated daily diary card matching Figma
              Container(
                padding: EdgeInsets.all(AppResponsive.value(sheetCtx, 16)),
                decoration: BoxDecoration(
                  color: AppColors.green,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            "Today's diary updated",
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.softGreen,
                              fontSize: AppResponsive.font(sheetCtx, 12),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        SizedBox(width: AppResponsive.value(sheetCtx, 8)),
                        Flexible(
                          child: Text(
                            '${_formatComma(remainingCal)} kcal remaining',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.9),
                              fontSize: AppResponsive.font(sheetCtx, 11.5),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: AppResponsive.value(sheetCtx, 10)),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Flexible(
                          child: RichText(
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            text: TextSpan(
                              children: [
                                TextSpan(
                                  text: _formatComma(consumedCal),
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: AppResponsive.font(sheetCtx, 24),
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                TextSpan(
                                  text: ' kcal',
                                  style: TextStyle(
                                    color: AppColors.softGreen,
                                    fontSize: AppResponsive.font(sheetCtx, 12),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        SizedBox(width: AppResponsive.value(sheetCtx, 8)),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            _DarkMacroChip('${consumedP}P'),
                            _DarkMacroChip('${consumedC}C'),
                            _DarkMacroChip('${consumedF}F'),
                          ],
                        ),
                      ],
                    ),
                    SizedBox(height: AppResponsive.value(sheetCtx, 12)),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(100),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 7,
                        backgroundColor: Colors.white.withValues(alpha: 0.18),
                        valueColor: const AlwaysStoppedAnimation(
                          AppColors.lime,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: AppResponsive.value(sheetCtx, 12)),
              Row(
                children: [
                  const Icon(
                    Icons.check_circle_outline_rounded,
                    color: AppColors.green,
                    size: 16,
                  ),
                  SizedBox(width: AppResponsive.value(sheetCtx, 6)),
                  Expanded(
                    child: Text(
                      'Diary, Home nutrition & Progress updated — no retry needed',
                      style: TextStyle(
                        color: AppColors.mutedGreen,
                        fontSize: AppResponsive.font(sheetCtx, 11),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: AppResponsive.value(sheetCtx, 16)),
              SizedBox(
                height: AppResponsive.value(sheetCtx, 52),
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(sheetCtx).pop();
                    final router = GoRouter.maybeOf(context);
                    router?.goNamed('food-diary');
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.green,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: EdgeInsets.symmetric(
                      horizontal: AppResponsive.value(sheetCtx, 18),
                    ),
                    shape: const StadiumBorder(),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'View in diary',
                          style: TextStyle(
                            fontSize: AppResponsive.font(sheetCtx, 14.5),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Container(
                        width: AppResponsive.value(sheetCtx, 32),
                        height: AppResponsive.value(sheetCtx, 32),
                        decoration: const BoxDecoration(
                          color: AppColors.lime,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.north_east_rounded,
                          color: AppColors.darkGreen,
                          size: 18,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: AppResponsive.value(sheetCtx, 10)),
              SizedBox(
                height: AppResponsive.value(sheetCtx, 48),
                child: OutlinedButton(
                  onPressed: () {
                    Navigator.of(sheetCtx).pop();
                    final router = GoRouter.maybeOf(context);
                    router?.go('/home');
                  },
                  style: OutlinedButton.styleFrom(
                    backgroundColor: AppColors.cream,
                    foregroundColor: AppColors.darkGreen,
                    side: const BorderSide(color: AppColors.borderGreen),
                    shape: const StadiumBorder(),
                  ),
                  child: Text(
                    'Return Home',
                    style: TextStyle(
                      fontSize: AppResponsive.font(sheetCtx, 14),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              SizedBox(height: AppResponsive.value(sheetCtx, 10)),
              Center(
                child: Text(
                  'You can edit this meal anytime in your diary.',
                  style: TextStyle(
                    color: AppColors.mutedGreen,
                    fontSize: AppResponsive.font(sheetCtx, 11),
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

String _formatComma(int value) {
  final str = value.toString();
  if (str.length <= 3) return str;
  final buf = StringBuffer();
  for (var i = 0; i < str.length; i++) {
    final rev = str.length - i;
    buf.write(str[i]);
    if (rev > 1 && rev % 3 == 1) buf.write(',');
  }
  return buf.toString();
}

class _MealThumb extends StatelessWidget {
  const _MealThumb({required this.imageUrl});

  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    final size = AppResponsive.value(context, 48);
    Widget fallback() => Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        color: AppColors.softGreen,
        shape: BoxShape.circle,
      ),
      child: const Icon(Icons.restaurant_rounded, color: AppColors.green),
    );

    if (imageUrl.isEmpty) return fallback();
    return ClipOval(
      child: imageUrl.startsWith('http')
          ? Image.network(
              imageUrl,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => fallback(),
            )
          : Image.asset(
              imageUrl,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => fallback(),
            ),
    );
  }
}

class _DarkMacroChip extends StatelessWidget {
  const _DarkMacroChip(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(100),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
