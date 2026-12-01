import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../domain/entities/logged_meal.dart';
import '../../domain/entities/meal_food_item.dart';
import '../../domain/entities/meal_nutrition.dart';

// Sections of the Meal Details screen, matching the Figma "Meal Details" frame
// (206:6964) at the 390 reference width. See
// docs/figma/meals/meal-details/design-notes.md.

const double _kCardRadius = 30;

/// Meal photo with rounded corners and an icon fallback.
class MealHeroImage extends StatelessWidget {
  const MealHeroImage({
    super.key,
    required this.imageUrl,
    required this.semanticLabel,
  });

  final String imageUrl;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final height = AppResponsive.value(context, 236);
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

    final Widget image;
    if (imageUrl.isEmpty) {
      image = fallback();
    } else if (imageUrl.startsWith('http')) {
      image = Image.network(
        imageUrl,
        width: double.infinity,
        height: height,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback(),
      );
    } else {
      image = Image.asset(
        imageUrl,
        width: double.infinity,
        height: height,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback(),
      );
    }

    return Semantics(
      image: true,
      label: semanticLabel,
      child: ExcludeSemantics(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppResponsive.value(context, 24)),
          child: image,
        ),
      ),
    );
  }
}

/// Small pill describing whether the meal counts toward daily totals.
class MealStatusChip extends StatelessWidget {
  const MealStatusChip({super.key, required this.label, required this.icon});

  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: AppResponsive.value(context, 12),
        vertical: AppResponsive.value(context, 6),
      ),
      decoration: BoxDecoration(
        color: AppColors.softGreen,
        borderRadius: BorderRadius.circular(100),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            color: AppColors.green,
            size: AppResponsive.value(context, 15),
          ),
          SizedBox(width: AppResponsive.value(context, 6)),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                color: AppColors.darkGreen,
                fontSize: AppResponsive.font(context, 12),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Meal name and its serving / logged-time line.
class MealTitleSection extends StatelessWidget {
  const MealTitleSection({
    super.key,
    required this.name,
    required this.subtitle,
  });

  final String name;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            name,
            style: TextStyle(
              fontSize: AppResponsive.font(context, 26),
              fontWeight: FontWeight.w800,
              color: AppColors.darkGreen,
              height: 1.15,
            ),
          ),
        ),
        if (subtitle.isNotEmpty) ...[
          SizedBox(height: AppResponsive.value(context, 8)),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: AppResponsive.font(context, 14),
              color: AppColors.mutedGreen,
            ),
          ),
        ],
      ],
    );
  }
}

/// "Estimated nutrition" card with calories and macro tiles.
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
        color: AppColors.surfaceGreen,
        borderRadius: BorderRadius.circular(
          AppResponsive.value(context, _kCardRadius),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            label:
                'Estimated nutrition, ${nutrition.calories} kilocalories, '
                '$subtitle',
            excludeSemantics: true,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      top: AppResponsive.value(context, 8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Estimated nutrition',
                          style: TextStyle(
                            fontSize: AppResponsive.font(context, 15),
                            fontWeight: FontWeight.w700,
                            color: AppColors.darkGreen,
                          ),
                        ),
                        SizedBox(height: AppResponsive.value(context, 6)),
                        Text(
                          subtitle,
                          style: TextStyle(
                            fontSize: AppResponsive.font(context, 12),
                            color: AppColors.mutedGreen,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(width: AppResponsive.value(context, 8)),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      NumberFormat.decimalPattern().format(nutrition.calories),
                      style: TextStyle(
                        fontSize: AppResponsive.font(context, 32),
                        fontWeight: FontWeight.w800,
                        color: AppColors.green,
                        height: 1.1,
                      ),
                    ),
                    SizedBox(height: AppResponsive.value(context, 2)),
                    Text(
                      'kcal',
                      style: TextStyle(
                        fontSize: AppResponsive.font(context, 12),
                        color: AppColors.mutedGreen,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 12)),
          Row(
            children: [
              Expanded(
                child: _MacroTile(
                  label: 'Protein',
                  value: nutrition.protein,
                  color: AppColors.softGreen,
                ),
              ),
              SizedBox(width: AppResponsive.value(context, 8)),
              Expanded(
                child: _MacroTile(
                  label: 'Carbs',
                  value: nutrition.carbs,
                  color: AppColors.yellow,
                ),
              ),
              SizedBox(width: AppResponsive.value(context, 8)),
              Expanded(
                child: _MacroTile(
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

class _MacroTile extends StatelessWidget {
  const _MacroTile({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$label $value',
      excludeSemantics: true,
      child: Container(
        padding: EdgeInsets.fromLTRB(
          AppResponsive.value(context, 10),
          AppResponsive.value(context, 9),
          AppResponsive.value(context, 10),
          AppResponsive.value(context, 10),
        ),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(AppResponsive.value(context, 16)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: AppResponsive.font(context, 13),
                color: AppColors.darkGreen,
              ),
            ),
            SizedBox(height: AppResponsive.value(context, 6)),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                maxLines: 1,
                style: TextStyle(
                  fontSize: AppResponsive.font(context, 14),
                  fontWeight: FontWeight.w800,
                  color: AppColors.darkGreen,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "What's in your bowl" list: one card with a row per food item.
class MealIngredientsSection extends StatelessWidget {
  const MealIngredientsSection({super.key, required this.foods});

  final List<MealFoodItem> foods;

  @override
  Widget build(BuildContext context) {
    final itemWord = foods.length == 1 ? 'item' : 'items';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            'What’s in your bowl',
            style: TextStyle(
              fontSize: AppResponsive.font(context, 20),
              fontWeight: FontWeight.w800,
              color: AppColors.darkGreen,
            ),
          ),
        ),
        SizedBox(height: AppResponsive.value(context, 6)),
        Text(
          'Estimated portions · ${foods.length} $itemWord',
          style: TextStyle(
            fontSize: AppResponsive.font(context, 13),
            color: AppColors.mutedGreen,
          ),
        ),
        SizedBox(height: AppResponsive.value(context, 10)),
        Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(
            horizontal: AppResponsive.value(context, 16),
            vertical: AppResponsive.value(context, 4),
          ),
          decoration: BoxDecoration(
            color: AppColors.yellow,
            borderRadius: BorderRadius.circular(
              AppResponsive.value(context, _kCardRadius),
            ),
          ),
          child: foods.isEmpty
              ? Padding(
                  padding: EdgeInsets.symmetric(
                    vertical: AppResponsive.value(context, 16),
                  ),
                  child: Text(
                    'No foods are listed for this meal.',
                    style: TextStyle(
                      fontSize: AppResponsive.font(context, 13),
                      color: AppColors.mutedGreen,
                    ),
                  ),
                )
              : Column(
                  children: [
                    for (var i = 0; i < foods.length; i++) ...[
                      if (i > 0)
                        Divider(
                          height: 1,
                          thickness: 1,
                          color: AppColors.darkGreen.withValues(alpha: .11),
                        ),
                      _IngredientRow(item: foods[i]),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

class _IngredientRow extends StatelessWidget {
  const _IngredientRow({required this.item});

  final MealFoodItem item;

  @override
  Widget build(BuildContext context) {
    final details =
        '${item.calculatedCalories} kcal · '
        '${item.calculatedProtein.round()} g P · '
        '${item.calculatedCarbs.round()} g C · '
        '${item.calculatedFat.round()} g F';
    final amount = '${item.amount} ${item.unit}';
    return Semantics(
      label: '${item.name}, $amount, $details',
      excludeSemantics: true,
      child: Padding(
        padding: EdgeInsets.symmetric(
          vertical: AppResponsive.value(context, 12),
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
                      fontSize: AppResponsive.font(context, 14.5),
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkGreen,
                    ),
                  ),
                  SizedBox(height: AppResponsive.value(context, 3)),
                  Text(
                    details,
                    style: TextStyle(
                      fontSize: AppResponsive.font(context, 12),
                      color: AppColors.mutedGreen,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: AppResponsive.value(context, 10)),
            Text(
              amount,
              style: TextStyle(
                fontSize: AppResponsive.font(context, 15),
                fontWeight: FontWeight.w800,
                color: AppColors.darkGreen,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Primary action ("Edit entry" / "Add to diary") and the secondary outline
/// action ("Delete meal" / "Edit meal").
class MealActionButtons extends StatelessWidget {
  const MealActionButtons({
    super.key,
    required this.onEdit,
    required this.onDeleteConfirmed,
    this.isScanReview = false,
    this.onConfirmSave,
    this.primaryLabelOverride,
  });

  final VoidCallback onEdit;
  final VoidCallback onDeleteConfirmed;
  final bool isScanReview;

  /// Saves the reviewed meal; null disables the action (for example while a
  /// save is in progress).
  final VoidCallback? onConfirmSave;

  /// Replaces the primary label, for example "Added to diary".
  final String? primaryLabelOverride;

  @override
  Widget build(BuildContext context) {
    final primaryLabel =
        primaryLabelOverride ??
        (isScanReview ? 'Confirm & save' : 'Edit entry');
    final primaryOnPressed = isScanReview ? onConfirmSave : onEdit;
    final helperStyle = TextStyle(
      fontSize: AppResponsive.font(context, 12),
      height: 1.45,
      color: AppColors.mutedGreen,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MealPrimaryPillButton(
          label: primaryLabel,
          icon: isScanReview
              ? Icons.check_rounded
              : Icons.arrow_outward_rounded,
          onPressed: primaryOnPressed,
        ),
        SizedBox(height: AppResponsive.value(context, 20)),
        _OutlinePillButton(
          label: 'Delete meal',
          icon: Icons.delete_outline_rounded,
          color: AppColors.errorRed,
          borderColor: AppColors.errorRed.withValues(alpha: .4),
          onPressed: () => _confirmDelete(context),
        ),
        SizedBox(height: AppResponsive.value(context, 14)),
        Text(
          isScanReview
              ? 'You’ll be asked to confirm before deleting. Nothing is added '
                    'to your diary until you confirm.'
              : 'You’ll be asked to confirm before deleting. Deleting removes '
                    'this meal from your diary, Home and Progress totals.',
          style: helperStyle,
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
        content: Text(
          isScanReview
              ? 'This meal isn’t saved yet. Delete it and discard your '
                    'changes?'
              : 'Are you sure you want to delete this meal?',
        ),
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
              style: TextStyle(
                color: AppColors.errorRed,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Green pill with a lime label and a lime icon circle, shared by the meal
/// flow screens ("Edit entry", "Add to diary", "Confirm & save"). A null
/// [onPressed] renders it disabled.
class MealPrimaryPillButton extends StatelessWidget {
  const MealPrimaryPillButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final circle = AppResponsive.value(context, 36);
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: enabled
            ? AppColors.green
            : AppColors.green.withValues(alpha: .6),
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(
            height: AppResponsive.value(context, 52),
            child: Padding(
              padding: EdgeInsets.only(
                left: AppResponsive.value(context, 20),
                right: AppResponsive.value(context, 8),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.lime,
                        fontSize: AppResponsive.font(context, 15),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Container(
                    width: circle,
                    height: circle,
                    decoration: const BoxDecoration(
                      color: AppColors.lime,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      icon,
                      color: AppColors.green,
                      size: AppResponsive.value(context, 20),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OutlinePillButton extends StatelessWidget {
  const _OutlinePillButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.borderColor,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final Color color;
  final Color borderColor;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: AppResponsive.value(context, 48),
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: AppResponsive.value(context, 20)),
        label: Text(
          label,
          style: TextStyle(
            fontSize: AppResponsive.font(context, 14),
            fontWeight: FontWeight.w700,
          ),
        ),
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.cream,
          foregroundColor: color,
          side: BorderSide(color: borderColor),
          shape: const StadiumBorder(),
        ),
      ),
    );
  }
}

/// Small footnote text.
class MealDetailsFootnote extends StatelessWidget {
  const MealDetailsFootnote({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: AppResponsive.font(context, 12),
        height: 1.45,
        color: AppColors.mutedGreen,
      ),
    );
  }
}

/// Header subtitle, for example "Wednesday, Oct 14 · Lunch at 12:30 PM".
String formatMealHeaderSubtitle(LoggedMeal meal) {
  final dayStr = DateFormat(
    'EEEE, MMM d',
  ).format(meal.loggedAt ?? DateTime.now());
  final timeStr = meal.timeLabel.contains('·')
      ? meal.timeLabel.split('·').last.trim()
      : meal.timeLabel;
  return '$dayStr · ${meal.category} at $timeStr';
}
