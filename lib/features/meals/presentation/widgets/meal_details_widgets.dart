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
    this.badgeLabel = 'LOGGED MEAL',
  });

  final double headerHeight;
  final String subtitle;
  final String badgeLabel;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return Container(
      width: double.infinity,
      height: topInset + AppResponsive.value(context, headerHeight),
      padding: EdgeInsets.fromLTRB(
        AppResponsive.value(context, 20),
        topInset + AppResponsive.value(context, 10),
        AppResponsive.value(context, 20),
        AppResponsive.value(context, 18),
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
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => Navigator.maybePop(context),
                  borderRadius: BorderRadius.circular(20),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: AppResponsive.value(context, 4),
                      vertical: AppResponsive.value(context, 4),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.arrow_back_ios_new_rounded,
                          color: Colors.white,
                          size: AppResponsive.value(context, 15),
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
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: AppResponsive.value(context, 10),
                  vertical: AppResponsive.value(context, 4),
                ),
                decoration: BoxDecoration(
                  color: AppColors.softGreen.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.restaurant_menu_rounded,
                      color: AppColors.lime,
                      size: AppResponsive.value(context, 13),
                    ),
                    SizedBox(width: AppResponsive.value(context, 4)),
                    Text(
                      badgeLabel,
                      style: TextStyle(
                        color: AppColors.lime,
                        fontSize: AppResponsive.font(context, 10),
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: AppResponsive.value(context, 10)),
          Center(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'Meal details',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: AppResponsive.font(context, 26),
                      fontWeight: FontWeight.w800,
                      height: 1.15,
                    ),
                  ),
                ),
                SizedBox(height: AppResponsive.value(context, 4)),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.softGreen,
                    fontSize: AppResponsive.font(context, 13),
                  ),
                ),
              ],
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
    final height = AppResponsive.value(context, 210);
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
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(AppResponsive.value(context, 16)),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 22)),
        border: Border.all(color: AppColors.softGreen, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: AppColors.darkGreen.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: AppResponsive.value(context, 10),
              vertical: AppResponsive.value(context, 5),
            ),
            decoration: BoxDecoration(
              color: AppColors.softGreen,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.check_circle_rounded,
                  size: AppResponsive.value(context, 14),
                  color: AppColors.darkGreen,
                ),
                SizedBox(width: AppResponsive.value(context, 6)),
                Flexible(
                  child: Text(
                    statusLabel ??
                        (meal.isEaten
                            ? 'Eaten · Included in daily totals'
                            : 'Planned · Not yet logged'),
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.darkGreen,
                      fontSize: AppResponsive.font(context, 11),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 10)),
          Text(
            meal.name,
            style: TextStyle(
              fontSize: AppResponsive.font(context, 22),
              fontWeight: FontWeight.w800,
              color: AppColors.darkGreen,
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 4)),
          Text(
            meal.servingLabel,
            style: TextStyle(
              fontSize: AppResponsive.font(context, 13),
              color: AppColors.mutedGreen,
            ),
          ),
        ],
      ),
    );
  }
}

class MealNutritionBreakdownCard extends StatelessWidget {
  const MealNutritionBreakdownCard({
    super.key,
    required this.nutrition,
    this.subtitle = 'Calculated from logged items',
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
                        fontSize: AppResponsive.font(context, 11),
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
          SizedBox(height: AppResponsive.value(context, 12)),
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
        horizontal: AppResponsive.value(context, 8),
      ),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 14)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontSize: AppResponsive.font(context, 15),
                fontWeight: FontWeight.w800,
                color: AppColors.darkGreen,
              ),
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 3)),
          Text(
            label,
            style: TextStyle(
              fontSize: AppResponsive.font(context, 10),
              fontWeight: FontWeight.w600,
              color: AppColors.darkGreen,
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
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'What’s in your meal',
                style: TextStyle(
                  fontSize: AppResponsive.font(context, 18),
                  fontWeight: FontWeight.w800,
                  color: AppColors.darkGreen,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: AppResponsive.value(context, 9),
                vertical: AppResponsive.value(context, 4),
              ),
              decoration: BoxDecoration(
                color: AppColors.softGreen,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                '${foods.length} ${foods.length == 1 ? 'item' : 'items'}',
                style: TextStyle(
                  fontSize: AppResponsive.font(context, 11),
                  fontWeight: FontWeight.w700,
                  color: AppColors.darkGreen,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: AppResponsive.value(context, 4)),
        Text(
          'Calculated from listed portions',
          style: TextStyle(
            fontSize: AppResponsive.font(context, 12),
            color: AppColors.mutedGreen,
          ),
        ),
        SizedBox(height: AppResponsive.value(context, 10)),
        Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(
            horizontal: AppResponsive.value(context, 16),
            vertical: AppResponsive.value(context, 6),
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(
              AppResponsive.value(context, 22),
            ),
            border: Border.all(color: AppColors.softGreen, width: 1.2),
            boxShadow: [
              BoxShadow(
                color: AppColors.darkGreen.withValues(alpha: 0.03),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            children: List.generate(foods.length, (index) {
              final item = foods[index];
              final isLast = index == foods.length - 1;
              return _IngredientRowItem(
                title: item.name,
                subtitle:
                    '${item.calculatedCalories} kcal · '
                    '${item.calculatedProtein.round()}g P · '
                    '${item.calculatedCarbs.round()}g C · '
                    '${item.calculatedFat.round()}g F',
                amount: '${item.amount} ${item.unit}',
                isLast: isLast,
              );
            }),
          ),
        ),
      ],
    );
  }
}

class _IngredientRowItem extends StatelessWidget {
  const _IngredientRowItem({
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.isLast,
  });

  final String title;
  final String subtitle;
  final String amount;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(vertical: AppResponsive.value(context, 11)),
      decoration: BoxDecoration(
        border: isLast
            ? null
            : const Border(
                bottom: BorderSide(color: AppColors.cream, width: 1.5),
              ),
      ),
      child: Row(
        children: [
          Container(
            width: AppResponsive.value(context, 8),
            height: AppResponsive.value(context, 8),
            decoration: const BoxDecoration(
              color: AppColors.lime,
              shape: BoxShape.circle,
            ),
          ),
          SizedBox(width: AppResponsive.value(context, 10)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: AppResponsive.font(context, 13),
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkGreen,
                  ),
                ),
                SizedBox(height: AppResponsive.value(context, 2)),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: AppResponsive.font(context, 11),
                    color: AppColors.mutedGreen,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: AppResponsive.value(context, 8),
              vertical: AppResponsive.value(context, 3),
            ),
            decoration: BoxDecoration(
              color: AppColors.cream,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              amount,
              style: TextStyle(
                fontSize: AppResponsive.font(context, 11),
                fontWeight: FontWeight.w700,
                color: AppColors.darkGreen,
              ),
            ),
          ),
        ],
      ),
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
    if (isScanReview) {
      return Column(
        children: [
          SizedBox(
            width: double.infinity,
            height: AppResponsive.value(context, 48),
            child: ElevatedButton.icon(
              onPressed: onConfirmSave,
              icon: Icon(
                Icons.check_circle_outline_rounded,
                size: AppResponsive.value(context, 20),
              ),
              label: Text(
                'Add to diary',
                style: TextStyle(
                  fontSize: AppResponsive.font(context, 14),
                  fontWeight: FontWeight.w700,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.green,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: const StadiumBorder(),
              ),
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 12)),
          SizedBox(
            width: double.infinity,
            height: AppResponsive.value(context, 46),
            child: OutlinedButton.icon(
              onPressed: onEdit,
              icon: Icon(
                Icons.edit_note_rounded,
                size: AppResponsive.value(context, 19),
              ),
              label: Text(
                'Edit meal',
                style: TextStyle(
                  fontSize: AppResponsive.font(context, 13),
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.darkGreen,
                side: const BorderSide(color: AppColors.softGreen, width: 1.5),
                shape: const StadiumBorder(),
              ),
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 10)),
          Text(
            'Review detected items and macros before saving, or edit portions first.',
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

    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          height: AppResponsive.value(context, 48),
          child: ElevatedButton.icon(
            onPressed: onEdit,
            icon: Icon(
              Icons.edit_note_rounded,
              size: AppResponsive.value(context, 20),
            ),
            label: Text(
              'Edit entry',
              style: TextStyle(
                fontSize: AppResponsive.font(context, 14),
                fontWeight: FontWeight.w700,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.green,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: const StadiumBorder(),
            ),
          ),
        ),
        SizedBox(height: AppResponsive.value(context, 12)),
        SizedBox(
          width: double.infinity,
          height: AppResponsive.value(context, 46),
          child: OutlinedButton.icon(
            onPressed: () => _confirmDelete(context),
            icon: Icon(
              Icons.delete_outline_rounded,
              size: AppResponsive.value(context, 18),
            ),
            label: Text(
              'Delete meal',
              style: TextStyle(
                fontSize: AppResponsive.font(context, 13),
                fontWeight: FontWeight.w600,
              ),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF9A4A37),
              side: const BorderSide(color: Color(0xFFD6B9A9)),
              shape: const StadiumBorder(),
            ),
          ),
        ),
        SizedBox(height: AppResponsive.value(context, 10)),
        Text(
          'Deleting removes this meal from your diary, Home, and Progress totals.',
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
              style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}

String formatMealHeaderSubtitle(LoggedMeal meal) {
  final dt = meal.effectiveLoggedAt;
  final dateLabel = DateFormat('EEEE, MMM d').format(dt);
  final timeLabel = DateFormat('h:mm a').format(dt);
  return '$dateLabel · ${meal.category} at $timeLabel';
}
