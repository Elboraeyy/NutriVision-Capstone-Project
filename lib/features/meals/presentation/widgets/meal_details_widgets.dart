import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../domain/entities/logged_meal.dart';
import '../../domain/entities/meal_food_item.dart';
import '../../domain/entities/meal_nutrition.dart';

class MealDetailsHeader extends StatelessWidget {
  const MealDetailsHeader({
    super.key,
    required this.headerHeight,
    required this.subtitle,
    this.badgeLabel,
  });

  final double headerHeight;
  final String subtitle;
  final String? badgeLabel;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return Container(
      width: double.infinity,
      height: topInset + AppResponsive.value(context, headerHeight),
      padding: EdgeInsets.fromLTRB(
        AppResponsive.value(context, 20),
        topInset + AppResponsive.value(context, 8),
        AppResponsive.value(context, 20),
        AppResponsive.value(context, 16),
      ),
      decoration: BoxDecoration(
        color: AppColors.green,
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(AppResponsive.value(context, 38)),
          bottomRight: Radius.circular(AppResponsive.value(context, 38)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => Navigator.maybePop(context),
              borderRadius: BorderRadius.circular(20),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: AppResponsive.value(context, 2),
                  vertical: AppResponsive.value(context, 4),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.arrow_back_rounded,
                      color: Colors.white,
                      size: AppResponsive.value(context, 18),
                    ),
                    SizedBox(width: AppResponsive.value(context, 6)),
                    Text(
                      'Back',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: AppResponsive.font(context, 13),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 8)),
          Text(
            'Meal details',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white,
              fontSize: AppResponsive.font(context, 26),
              fontWeight: FontWeight.w800,
              height: 1.15,
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 4)),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: AppColors.softGreen,
              fontSize: AppResponsive.font(context, 12.5),
            ),
          ),
        ],
      ),
    );
  }
}

class MealHeroImage extends StatelessWidget {
  const MealHeroImage({super.key, required this.imageUrl});

  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    final height = AppResponsive.value(context, 200);
    Widget fallback() => Container(
      width: double.infinity,
      height: height,
      color: AppColors.softGreen,
      alignment: Alignment.center,
      child: Icon(
        Icons.restaurant_rounded,
        size: AppResponsive.value(context, 54),
        color: AppColors.green,
      ),
    );

    final Widget imageWidget;
    if (imageUrl.isEmpty) {
      imageWidget = fallback();
    } else if (imageUrl.startsWith('http')) {
      imageWidget = Image.network(
        imageUrl,
        width: double.infinity,
        height: height,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback(),
      );
    } else {
      imageWidget = Image.asset(
        imageUrl,
        width: double.infinity,
        height: height,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback(),
      );
    }

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 24)),
        boxShadow: [
          BoxShadow(
            color: AppColors.darkGreen.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 24)),
        child: imageWidget,
      ),
    );
  }
}

class MealTitleSection extends StatelessWidget {
  const MealTitleSection({super.key, required this.meal, this.statusLabel});

  final LoggedMeal meal;
  final String? statusLabel;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          meal.name,
          style: TextStyle(
            fontSize: AppResponsive.font(context, 24),
            fontWeight: FontWeight.w800,
            color: AppColors.darkGreen,
            height: 1.15,
          ),
        ),
        SizedBox(height: AppResponsive.value(context, 4)),
        Text(
          statusLabel ??
              (meal.servingLabel.isNotEmpty
                  ? meal.servingLabel
                  : meal.timeLabel),
          style: TextStyle(
            fontSize: AppResponsive.font(context, 12.5),
            color: AppColors.mutedGreen,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class MealNutritionBreakdownCard extends StatelessWidget {
  const MealNutritionBreakdownCard({
    super.key,
    required this.nutrition,
    this.subtitle = 'For the whole meal',
  });

  final MealNutrition nutrition;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(AppResponsive.value(context, 16)),
      decoration: BoxDecoration(
        color: AppColors.softGreen,
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Estimated nutrition',
                      style: TextStyle(
                        fontSize: AppResponsive.font(context, 15),
                        fontWeight: FontWeight.w800,
                        color: AppColors.darkGreen,
                      ),
                    ),
                    SizedBox(height: AppResponsive.value(context, 4)),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: AppResponsive.font(context, 11.5),
                        color: AppColors.mutedGreen,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${nutrition.calories}',
                    style: TextStyle(
                      fontSize: AppResponsive.font(context, 28),
                      fontWeight: FontWeight.w800,
                      color: AppColors.darkGreen,
                      height: 1,
                    ),
                  ),
                  SizedBox(height: AppResponsive.value(context, 3)),
                  Text(
                    'kcal',
                    style: TextStyle(
                      fontSize: AppResponsive.font(context, 11),
                      fontWeight: FontWeight.w600,
                      color: AppColors.mutedGreen,
                    ),
                  ),
                ],
              ),
            ],
          ),
          SizedBox(height: AppResponsive.value(context, 14)),
          Row(
            children: [
              Expanded(
                child: _MacroPill(
                  label: 'Protein',
                  value: nutrition.protein,
                  color: AppColors.cream,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MacroPill(
                  label: 'Carbs',
                  value: nutrition.carbs,
                  color: AppColors.yellow,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MacroPill(
                  label: 'Fat',
                  value: nutrition.fat,
                  color: AppColors.peach,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MacroPill extends StatelessWidget {
  const _MacroPill({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        vertical: AppResponsive.value(context, 10),
        horizontal: AppResponsive.value(context, 10),
      ),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 14)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: AppResponsive.font(context, 10.5),
              fontWeight: FontWeight.w600,
              color: AppColors.mutedGreen,
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 4)),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontSize: AppResponsive.font(context, 15.5),
                fontWeight: FontWeight.w800,
                color: AppColors.darkGreen,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class MealIngredientsSection extends StatelessWidget {
  const MealIngredientsSection({super.key, required this.foods});

  final List<MealFoodItem> foods;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "What's in your bowl",
          style: TextStyle(
            fontSize: AppResponsive.font(context, 18),
            fontWeight: FontWeight.w800,
            color: AppColors.darkGreen,
          ),
        ),
        SizedBox(height: AppResponsive.value(context, 3)),
        Text(
          'Estimated portions · ${foods.length} ${foods.length == 1 ? 'item' : 'items'}',
          style: TextStyle(
            fontSize: AppResponsive.font(context, 12),
            color: AppColors.mutedGreen,
          ),
        ),
        SizedBox(height: AppResponsive.value(context, 10)),
        ...List.generate(foods.length, (index) {
          final item = foods[index];
          return Padding(
            padding: EdgeInsets.only(
              bottom: index == foods.length - 1
                  ? 0
                  : AppResponsive.value(context, 10),
            ),
            child: Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(
                horizontal: AppResponsive.value(context, 16),
                vertical: AppResponsive.value(context, 14),
              ),
              decoration: BoxDecoration(
                color: index.isEven
                    ? const Color(0xFFF3E7BE)
                    : AppColors.softGreen.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(
                  AppResponsive.value(context, 18),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.name,
                          style: TextStyle(
                            fontSize: AppResponsive.font(context, 14),
                            fontWeight: FontWeight.w700,
                            color: AppColors.darkGreen,
                          ),
                        ),
                        SizedBox(height: AppResponsive.value(context, 2)),
                        Text(
                          '${item.calculatedCalories} kcal · '
                          '${item.calculatedProtein.round()}g P · '
                          '${item.calculatedCarbs.round()}g C · '
                          '${item.calculatedFat.round()}g F',
                          style: TextStyle(
                            fontSize: AppResponsive.font(context, 11),
                            color: AppColors.mutedGreen,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '${item.amount} ${item.unit}',
                    style: TextStyle(
                      fontSize: AppResponsive.font(context, 13.5),
                      fontWeight: FontWeight.w800,
                      color: AppColors.darkGreen,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

class MealActionButtons extends StatelessWidget {
  const MealActionButtons({
    super.key,
    required this.onEdit,
    required this.onDeleteConfirmed,
    this.isScanReview = false,
    this.onConfirmSave,
  });

  final VoidCallback onEdit;
  final VoidCallback onDeleteConfirmed;
  final bool isScanReview;
  final VoidCallback? onConfirmSave;

  @override
  Widget build(BuildContext context) {
    final primaryLabel = isScanReview ? 'Add to diary' : 'Edit entry';
    final primaryOnPressed = isScanReview ? onConfirmSave : onEdit;

    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          height: AppResponsive.value(context, 52),
          child: ElevatedButton(
            onPressed: primaryOnPressed,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.green,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: EdgeInsets.symmetric(
                horizontal: AppResponsive.value(context, 18),
              ),
              shape: const StadiumBorder(),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    primaryLabel,
                    style: TextStyle(
                      fontSize: AppResponsive.font(context, 15),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Container(
                  width: AppResponsive.value(context, 32),
                  height: AppResponsive.value(context, 32),
                  decoration: const BoxDecoration(
                    color: AppColors.lime,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.check_rounded,
                    color: AppColors.darkGreen,
                    size: AppResponsive.value(context, 19),
                  ),
                ),
              ],
            ),
          ),
        ),
        SizedBox(height: AppResponsive.value(context, 12)),
        SizedBox(
          width: double.infinity,
          height: AppResponsive.value(context, 48),
          child: isScanReview
              ? OutlinedButton.icon(
                  onPressed: onEdit,
                  icon: Icon(
                    Icons.edit_note_rounded,
                    size: AppResponsive.value(context, 19),
                  ),
                  label: Text(
                    'Edit meal',
                    style: TextStyle(
                      fontSize: AppResponsive.font(context, 13.5),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: AppColors.cream,
                    foregroundColor: AppColors.darkGreen,
                    side: const BorderSide(color: AppColors.borderGreen),
                    shape: const StadiumBorder(),
                  ),
                )
              : OutlinedButton.icon(
                  onPressed: () => _confirmDelete(context),
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: AppResponsive.value(context, 18),
                  ),
                  label: Text(
                    'Delete meal',
                    style: TextStyle(
                      fontSize: AppResponsive.font(context, 13.5),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: AppColors.cream,
                    foregroundColor: AppColors.errorRed,
                    side: const BorderSide(color: Color(0xFFD6B9A9)),
                    shape: const StadiumBorder(),
                  ),
                ),
        ),
        SizedBox(height: AppResponsive.value(context, 10)),
        Text(
          isScanReview
              ? 'Review detected items and macros before saving, or edit portions first.'
              : 'Deleting removes this meal from your diary, Home, and Progress totals.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: AppResponsive.font(context, 11),
            height: 1.4,
            color: AppColors.mutedGreen,
          ),
        ),
      ],
    );
  }

  void _confirmDelete(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.cream,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Delete meal?'),
        content: const Text('Are you sure you want to delete this meal?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text(
              'Cancel',
              style: TextStyle(color: AppColors.darkGreen),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              onDeleteConfirmed();
            },
            child: const Text(
              'Delete',
              style: TextStyle(color: Colors.red, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

String formatMealHeaderSubtitle(LoggedMeal meal) {
  final dayStr = DateFormat(
    'EEEE, MMM d',
  ).format(meal.loggedAt ?? DateTime.now());
  final timeStr = meal.timeLabel.contains('·')
      ? meal.timeLabel.split('·').last.trim()
      : meal.timeLabel;
  return '$dayStr · ${meal.category} at $timeStr';
}
