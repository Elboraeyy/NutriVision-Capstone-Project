import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_progress_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../onboarding/presentation/bloc/onboarding_bloc.dart';
import '../../domain/entities/logged_meal.dart';
import '../bloc/meals_bloc.dart';
import '../../../../core/widgets/app_primary_pill_button.dart';
import '../../../../core/widgets/app_motion.dart';

// "Meal saved to diary" sheet, matching the Figma "Popup Confirmation" frame
// (206:7452) at the 390 reference width. See
// docs/figma/meals/popup-confirmation/design-notes.md.

/// Today's eaten totals shown in the sheet, including the saved meal.
class _DayTotals {
  const _DayTotals({
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.goal,
  });

  final int calories;
  final int protein;
  final int carbs;
  final int fat;
  final int goal;

  int get remaining => goal > calories ? goal - calories : 0;

  double get progress => goal > 0 ? (calories / goal).clamp(0.0, 1.0) : 0.0;
}

_DayTotals _dayTotals(BuildContext context, LoggedMeal savedMeal) {
  var goal = 2000;
  try {
    goal = BlocProvider.of<OnboardingBloc>(
      context,
      listen: false,
    ).state.targets.calories;
  } catch (_) {}

  var calories = savedMeal.nutrition.calories;
  var protein = savedMeal.nutrition.proteinGrams;
  var carbs = savedMeal.nutrition.carbsGrams;
  var fat = savedMeal.nutrition.fatGrams;

  try {
    final todayMeals = BlocProvider.of<MealsBloc>(
      context,
      listen: false,
    ).state.todayMeals;
    if (todayMeals.isNotEmpty) {
      calories = 0;
      protein = 0;
      carbs = 0;
      fat = 0;
      var includesSaved = false;
      for (final meal in todayMeals) {
        if (!meal.isEaten) continue;
        if (meal.id == savedMeal.id) includesSaved = true;
        calories += meal.nutrition.calories;
        protein += meal.nutrition.proteinGrams;
        carbs += meal.nutrition.carbsGrams;
        fat += meal.nutrition.fatGrams;
      }
      if (!includesSaved) {
        calories += savedMeal.nutrition.calories;
        protein += savedMeal.nutrition.proteinGrams;
        carbs += savedMeal.nutrition.carbsGrams;
        fat += savedMeal.nutrition.fatGrams;
      }
    }
  } catch (_) {}

  return _DayTotals(
    calories: calories,
    protein: protein,
    carbs: carbs,
    fat: fat,
    goal: goal,
  );
}

/// Shows the "Meal saved to diary" sheet with the logged meal summary and
/// today's updated calorie and macro totals. Call it only after the save
/// succeeded; the sheet itself is the success feedback. Resolves to true when
/// the user chose "View in diary" or "Return home", false when they closed
/// it otherwise.
Future<bool> showMealSavedConfirmation(
  BuildContext context, {
  required LoggedMeal savedMeal,
}) async {
  final totals = _dayTotals(context, savedMeal);

  final chose = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.cream,
    barrierColor: Colors.black.withValues(alpha: .4),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppResponsive.value(context, 32)),
      ),
    ),
    builder: (sheetContext) => _MealSavedSheet(
      meal: savedMeal,
      totals: totals,
      onViewDiary: () {
        Navigator.of(sheetContext).pop(true);
        GoRouter.maybeOf(context)?.goNamed('food-diary');
      },
      onReturnHome: () {
        Navigator.of(sheetContext).pop(true);
        GoRouter.maybeOf(context)?.go('/home');
      },
    ),
  );
  return chose ?? false;
}

class _MealSavedSheet extends StatelessWidget {
  const _MealSavedSheet({
    required this.meal,
    required this.totals,
    required this.onViewDiary,
    required this.onReturnHome,
  });

  final LoggedMeal meal;
  final _DayTotals totals;
  final VoidCallback onViewDiary;
  final VoidCallback onReturnHome;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    final loggedAt = meal.loggedAt ?? DateTime.now();
    final dateTimeText =
        '${DateFormat('MMM d').format(loggedAt)} · ${meal.category} · '
        '${DateFormat('h:mm a').format(loggedAt)}';

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(v(20), v(13), v(20), v(6)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: v(40),
                height: v(4),
                decoration: BoxDecoration(
                  color: AppColors.borderGreen,
                  borderRadius: BorderRadius.circular(v(4)),
                ),
              ),
            ),
            SizedBox(height: v(13)),
            _SavedTitle(subtitle: dateTimeText),
            SizedBox(height: v(16)),
            _SavedMealCard(meal: meal),
            SizedBox(height: v(16)),
            _DayTotalsCard(totals: totals),
            SizedBox(height: v(14)),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: EdgeInsets.only(top: v(2)),
                  child: Icon(
                    Icons.check_circle_outline_rounded,
                    color: AppColors.lime,
                    size: v(18),
                  ),
                ),
                SizedBox(width: v(8)),
                Expanded(
                  child: Text(
                    'Saved. Your Diary and Progress are updated.',
                    style: TextStyle(
                      color: AppColors.mutedGreen,
                      fontSize: AppResponsive.font(context, 13),
                      height: 1.2,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: v(16)),
            AppPrimaryPillButton(
              label: 'View in diary',
              icon: Icons.arrow_outward_rounded,
              onPressed: onViewDiary,
            ),
            SizedBox(height: v(8)),
            SizedBox(
              height: v(52),
              child: OutlinedButton(
                onPressed: onReturnHome,
                style: OutlinedButton.styleFrom(
                  backgroundColor: AppColors.cream,
                  foregroundColor: AppColors.darkGreen,
                  side: const BorderSide(color: AppColors.borderGreen),
                  shape: const StadiumBorder(),
                ),
                child: Text(
                  'Return Home',
                  style: TextStyle(
                    fontSize: AppResponsive.font(context, 15),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            SizedBox(height: v(15)),
            Text(
              'You can edit this meal anytime in your diary.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.mutedGreen,
                fontSize: AppResponsive.font(context, 13),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Lime check circle, title (announced when the sheet opens), and date line.
class _SavedTitle extends StatelessWidget {
  const _SavedTitle({required this.subtitle});

  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final circle = AppResponsive.value(context, 40);
    return Row(
      children: [
        Container(
          width: circle,
          height: circle,
          decoration: const BoxDecoration(
            color: AppColors.lime,
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.check_rounded,
            color: AppColors.green,
            size: AppResponsive.value(context, 22),
          ),
        ),
        SizedBox(width: AppResponsive.value(context, 12)),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                liveRegion: true,
                child: Text(
                  'Meal saved to diary',
                  style: TextStyle(
                    color: AppColors.darkGreen,
                    fontSize: AppResponsive.font(context, 18),
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                  ),
                ),
              ),
              SizedBox(height: AppResponsive.value(context, 2)),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.mutedGreen,
                  fontSize: AppResponsive.font(context, 14),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Saved meal row: thumbnail, name, calories and macros.
class _SavedMealCard extends StatelessWidget {
  const _SavedMealCard({required this.meal});

  final LoggedMeal meal;

  @override
  Widget build(BuildContext context) {
    final n = meal.nutrition;
    final valueStyle = TextStyle(
      fontSize: AppResponsive.font(context, 15),
      color: AppColors.mutedGreen,
    );
    return Semantics(
      label:
          '${meal.name}, ${n.calories} kilocalories, protein '
          '${n.proteinGrams} grams, carbs ${n.carbsGrams} grams, fat '
          '${n.fatGrams} grams',
      excludeSemantics: true,
      child: Container(
        padding: EdgeInsets.all(AppResponsive.value(context, 10)),
        decoration: BoxDecoration(
          color: AppColors.surfaceGreen,
          borderRadius: BorderRadius.circular(AppResponsive.value(context, 24)),
        ),
        child: Row(
          children: [
            _MealThumb(imageUrl: meal.imageUrl),
            SizedBox(width: AppResponsive.value(context, 12)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    meal.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.darkGreen,
                      fontSize: AppResponsive.font(context, 16),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(height: AppResponsive.value(context, 4)),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '${n.calories} kcal',
                          style: valueStyle.copyWith(
                            color: AppColors.darkGreen,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        TextSpan(
                          text:
                              '  ·  ${n.proteinGrams}P  ·  ${n.carbsGrams}C'
                              '  ·  ${n.fatGrams}F',
                        ),
                      ],
                    ),
                    style: valueStyle,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dark green "Today's diary updated" card with totals, macros and progress.
class _DayTotalsCard extends StatelessWidget {
  const _DayTotalsCard({required this.totals});

  final _DayTotals totals;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    final number = NumberFormat.decimalPattern();
    final labelStyle = TextStyle(
      fontSize: AppResponsive.font(context, 13),
      color: Colors.white,
    );

    return Semantics(
      label:
          'Today’s diary updated. ${number.format(totals.calories)} '
          'kilocalories eaten, ${number.format(totals.remaining)} remaining. '
          'Protein ${totals.protein} grams, carbs ${totals.carbs} grams, fat '
          '${totals.fat} grams',
      excludeSemantics: true,
      child: Container(
        padding: EdgeInsets.fromLTRB(v(14), v(14), v(14), v(14)),
        decoration: BoxDecoration(
          color: AppColors.green,
          borderRadius: BorderRadius.circular(v(26)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: v(8),
              runSpacing: v(4),
              children: [
                Text(
                  "Today's diary updated",
                  style: labelStyle.copyWith(
                    color: AppColors.lime,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${number.format(totals.remaining)} kcal remaining',
                  style: labelStyle,
                ),
              ],
            ),
            SizedBox(height: v(5)),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: v(8),
              runSpacing: v(8),
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: number.format(totals.calories),
                        style: TextStyle(
                          fontSize: AppResponsive.font(context, 28),
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          height: 1.15,
                        ),
                      ),
                      const TextSpan(text: ' kcal'),
                    ],
                  ),
                  style: labelStyle,
                ),
                Wrap(
                  spacing: v(6),
                  runSpacing: v(6),
                  children: [
                    _DarkMacroChip(
                      label: '${totals.protein}P',
                      color: AppColors.softGreen,
                    ),
                    _DarkMacroChip(
                      label: '${totals.carbs}C',
                      color: AppColors.yellow,
                    ),
                    _DarkMacroChip(
                      label: '${totals.fat}F',
                      color: AppColors.peach,
                    ),
                  ],
                ),
              ],
            ),
            SizedBox(height: v(12)),
            ClipRRect(
              borderRadius: BorderRadius.circular(v(6)),
              child: AppAnimatedProgress(
                value: totals.progress,
                builder: (context, animated) => LinearProgressIndicator(
                  value: animated,
                  minHeight: v(6),
                  backgroundColor: Colors.white.withValues(alpha: .15),
                  valueColor: AlwaysStoppedAnimation(
                    AppProgressColors.of(
                      totals.calories,
                      totals.goal,
                      base: AppColors.lime,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MealThumb extends StatelessWidget {
  const _MealThumb({required this.imageUrl});

  /// Image URL from the meal data; an icon is shown when it is empty or fails.
  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    final size = AppResponsive.value(context, 64);
    Widget fallback() => Container(
      width: size,
      height: size,
      color: AppColors.softGreen,
      child: Icon(
        Icons.restaurant_rounded,
        color: AppColors.green,
        size: AppResponsive.value(context, 28),
      ),
    );

    final Widget image;
    if (imageUrl.isEmpty) {
      image = fallback();
    } else if (imageUrl.startsWith('http')) {
      image = Image.network(
        imageUrl,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback(),
      );
    } else {
      image = Image.asset(
        imageUrl,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback(),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppResponsive.value(context, 16)),
      child: image,
    );
  }
}

class _DarkMacroChip extends StatelessWidget {
  const _DarkMacroChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: AppResponsive.value(context, 8),
        vertical: AppResponsive.value(context, 3),
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 20)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: AppResponsive.font(context, 13),
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
