import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../domain/entities/meal_food_item.dart';
import '../../domain/entities/meal_nutrition.dart';
import '../../../../core/utils/kitchen_units.dart';

// Sections of the meal review screen ("Make it your meal"), matching the Figma
// "Edit Entry" frame (206:7560) at the 390 reference width. See
// docs/figma/meals/edit-entry/design-notes.md.

const double _kFieldRadius = 18;
const double _kSmallFieldRadius = 12;

/// Header title and subtitle for the review screen.
({String title, String subtitle}) mealReviewHeaderText({
  required bool isEditing,
  required bool isScan,
  bool isSaved = false,
}) {
  if (isSaved) {
    return (title: 'Make it your meal', subtitle: 'Saved to your diary');
  }
  if (isEditing) {
    return (
      title: 'Update your meal',
      subtitle: 'Saved meals count toward your daily totals',
    );
  }
  return (
    title: 'Make it your meal',
    subtitle: isScan
        ? 'Review the AI results · Not saved yet'
        : 'Add foods and portions · Not saved yet',
  );
}

/// Cream outlined field used by the review form. [minHeight] keeps the Figma
/// height while letting large text grow the field instead of clipping it.
class _ReviewField extends StatelessWidget {
  const _ReviewField({
    required this.semanticsLabel,
    required this.child,
    required this.minHeight,
    required this.radius,
    this.onTap,
    this.padding,
  });

  final String semanticsLabel;
  final Widget child;
  final double minHeight;
  final double radius;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(radius);
    return Semantics(
      button: onTap != null,
      label: semanticsLabel,
      excludeSemantics: true,
      child: Material(
        color: AppColors.cream,
        shape: RoundedRectangleBorder(
          borderRadius: borderRadius,
          side: const BorderSide(color: AppColors.borderGreen),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: Padding(
              padding:
                  padding ??
                  EdgeInsets.symmetric(
                    horizontal: AppResponsive.value(context, 14),
                    vertical: AppResponsive.value(context, 6),
                  ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Text plus trailing icon inside a [_ReviewField].
class _FieldContent extends StatelessWidget {
  const _FieldContent({
    required this.text,
    required this.icon,
    this.fontWeight = FontWeight.w700,
  });

  final String text;
  final IconData icon;
  final FontWeight fontWeight;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: AppResponsive.font(context, 15),
              fontWeight: fontWeight,
              color: AppColors.darkGreen,
            ),
          ),
        ),
        SizedBox(width: AppResponsive.value(context, 8)),
        Icon(
          icon,
          size: AppResponsive.value(context, 20),
          color: AppColors.darkGreen,
        ),
      ],
    );
  }
}

/// Meal thumbnail, editable meal name, occasion picker, and time picker.
class MealInfoCard extends StatelessWidget {
  const MealInfoCard({
    super.key,
    required this.mealName,
    required this.category,
    required this.timeLabel,
    required this.imageUrl,
    this.photoBytes,
    this.onEditName,
    this.onSelectCategory,
    this.onSelectTime,
  });

  final String mealName;
  final String category;
  final String timeLabel;

  /// Image URL from the meal data; an icon is shown when it is empty or fails.
  final String imageUrl;

  /// The scanned photo, shown instead of [imageUrl] while reviewing.
  final Uint8List? photoBytes;
  final VoidCallback? onEditName;
  final VoidCallback? onSelectCategory;
  final VoidCallback? onSelectTime;

  Widget _buildThumbnail(BuildContext context) {
    final size = AppResponsive.value(context, 66);
    Widget fallback() => Container(
      width: size,
      height: size,
      color: AppColors.softGreen,
      child: Icon(
        Icons.restaurant_rounded,
        size: AppResponsive.value(context, 28),
        color: AppColors.green,
      ),
    );

    final Widget image;
    if (photoBytes != null) {
      image = Image.memory(
        photoBytes!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback(),
      );
    } else if (imageUrl.isEmpty) {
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
    return ExcludeSemantics(child: ClipOval(child: image));
  }

  @override
  Widget build(BuildContext context) {
    final pillRadius = AppResponsive.value(context, 30);
    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            _buildThumbnail(context),
            SizedBox(width: AppResponsive.value(context, 14)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ExcludeSemantics(
                    child: Text(
                      'Meal name',
                      style: TextStyle(
                        fontSize: AppResponsive.font(context, 13),
                        color: AppColors.mutedGreen,
                      ),
                    ),
                  ),
                  SizedBox(height: AppResponsive.value(context, 6)),
                  _ReviewField(
                    semanticsLabel: 'Meal name, $mealName. Edit',
                    minHeight: AppResponsive.value(context, 47),
                    radius: AppResponsive.value(context, _kFieldRadius),
                    onTap: onEditName,
                    child: _FieldContent(
                      text: mealName,
                      icon: Icons.edit_outlined,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: AppResponsive.value(context, 17)),
        Row(
          children: [
            Expanded(
              child: _ReviewField(
                semanticsLabel: 'Meal occasion, $category. Change',
                minHeight: AppResponsive.value(context, 43),
                radius: pillRadius,
                onTap: onSelectCategory,
                child: _FieldContent(
                  text: category,
                  icon: Icons.keyboard_arrow_down_rounded,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            SizedBox(width: AppResponsive.value(context, 9)),
            Expanded(
              child: _ReviewField(
                semanticsLabel: 'Meal time, $timeLabel. Edit',
                minHeight: AppResponsive.value(context, 43),
                radius: pillRadius,
                onTap: onSelectTime,
                child: _FieldContent(
                  text: timeLabel,
                  icon: Icons.edit_outlined,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Editable food row: name, remove action, portion amount, and unit.
class FoodItemCard extends StatelessWidget {
  const FoodItemCard({
    super.key,
    required this.item,
    this.onEditFood,
    this.onEditAmount,
    this.onSelectUnit,
    this.onDelete,
  });

  final MealFoodItem item;
  final VoidCallback? onEditFood;
  final VoidCallback? onEditAmount;
  final VoidCallback? onSelectUnit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final fieldRadius = AppResponsive.value(context, _kSmallFieldRadius);
    final boxHeight = AppResponsive.value(context, 38);
    final valueStyle = TextStyle(
      fontSize: AppResponsive.font(context, 15),
      fontWeight: FontWeight.w700,
      color: AppColors.darkGreen,
    );
    final portionLabel = item.warning ? 'Est. portion · check' : 'Est. portion';

    return Container(
      padding: EdgeInsets.all(AppResponsive.value(context, 12)),
      decoration: BoxDecoration(
        color: AppColors.surfaceGreen,
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 20)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _ReviewField(
                  semanticsLabel: 'Edit ${item.name}',
                  minHeight: AppResponsive.value(context, 40),
                  radius: fieldRadius,
                  onTap: onEditFood,
                  padding: EdgeInsets.symmetric(
                    horizontal: AppResponsive.value(context, 10),
                    vertical: AppResponsive.value(context, 4),
                  ),
                  child: _FieldContent(
                    text: item.name,
                    icon: Icons.edit_outlined,
                  ),
                ),
              ),
              SizedBox(width: AppResponsive.value(context, 4)),
              IconButton(
                onPressed: onDelete,
                tooltip: 'Remove ${item.name}',
                icon: const Icon(Icons.delete_outline_rounded),
                iconSize: AppResponsive.value(context, 22),
                color: AppColors.darkGreen,
                constraints: BoxConstraints.tightFor(
                  width: AppResponsive.value(context, 40),
                  height: AppResponsive.value(context, 40),
                ),
                padding: EdgeInsets.zero,
              ),
            ],
          ),
          SizedBox(height: AppResponsive.value(context, 9)),
          Row(
            children: [
              Expanded(
                child: Text(
                  portionLabel,
                  style: TextStyle(
                    fontSize: AppResponsive.font(context, 13),
                    color: AppColors.mutedGreen,
                  ),
                ),
              ),
              SizedBox(width: AppResponsive.value(context, 8)),
              _ReviewField(
                semanticsLabel:
                    'Portion of ${item.name}, ${item.amount} ${unitLabel(item.unit)}. '
                    'Edit',
                minHeight: boxHeight,
                radius: fieldRadius,
                onTap: onEditAmount,
                padding: EdgeInsets.symmetric(
                  horizontal: AppResponsive.value(context, 6),
                ),
                child: SizedBox(
                  width: AppResponsive.value(context, 58),
                  height: boxHeight - 2,
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(item.amount, style: valueStyle),
                    ),
                  ),
                ),
              ),
              SizedBox(width: AppResponsive.value(context, 9)),
              _ReviewField(
                semanticsLabel:
                    'Unit for ${item.name}, ${unitLabel(item.unit)}. Change',
                minHeight: boxHeight,
                radius: fieldRadius,
                onTap: onSelectUnit,
                padding: EdgeInsets.symmetric(
                  horizontal: AppResponsive.value(context, 6),
                ),
                child: SizedBox(
                  width: AppResponsive.value(context, 50),
                  height: boxHeight - 2,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            unitLabel(item.unit),
                            style: valueStyle.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: AppResponsive.value(context, 4)),
                      Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: AppResponsive.value(context, 18),
                        color: AppColors.darkGreen,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Persistent yellow notice for portions or allergens that need checking.
class PortionWarningCard extends StatelessWidget {
  const PortionWarningCard({
    super.key,
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: AppResponsive.value(context, 16),
        vertical: AppResponsive.value(context, 14),
      ),
      decoration: BoxDecoration(
        color: AppColors.yellow,
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 20)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            color: AppColors.darkGreen,
            size: AppResponsive.value(context, 20),
            semanticLabel: 'Warning',
          ),
          SizedBox(width: AppResponsive.value(context, 12)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: AppResponsive.font(context, 14.5),
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkGreen,
                  ),
                ),
                SizedBox(height: AppResponsive.value(context, 4)),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: AppResponsive.font(context, 13),
                    color: AppColors.darkGreen,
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

/// "Estimated nutrition" card for the draft: calories and macro tiles.
class MealNutritionBreakdown extends StatelessWidget {
  const MealNutritionBreakdown({super.key, required this.nutrition});

  final MealNutrition nutrition;

  @override
  Widget build(BuildContext context) {
    final calories = NumberFormat.decimalPattern().format(nutrition.calories);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        AppResponsive.value(context, 14),
        AppResponsive.value(context, 14),
        AppResponsive.value(context, 14),
        AppResponsive.value(context, 14),
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceGreen,
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 28)),
      ),
      child: Column(
        children: [
          Semantics(
            label: 'Estimated nutrition, $calories kilocalories',
            excludeSemantics: true,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: Text(
                    'Estimated nutrition',
                    style: TextStyle(
                      fontSize: AppResponsive.font(context, 15.5),
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkGreen,
                    ),
                  ),
                ),
                Text(
                  calories,
                  style: TextStyle(
                    fontSize: AppResponsive.font(context, 32),
                    fontWeight: FontWeight.w800,
                    color: AppColors.green,
                    height: 1.1,
                  ),
                ),
                SizedBox(width: AppResponsive.value(context, 4)),
                Text(
                  'kcal',
                  style: TextStyle(
                    fontSize: AppResponsive.font(context, 13),
                    color: AppColors.darkGreen,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 12)),
          Row(
            children: [
              Expanded(
                child: _ReviewMacroTile(
                  label: 'Protein',
                  amount: nutrition.protein,
                  color: AppColors.softGreen,
                ),
              ),
              SizedBox(width: AppResponsive.value(context, 9)),
              Expanded(
                child: _ReviewMacroTile(
                  label: 'Carbs',
                  amount: nutrition.carbs,
                  color: AppColors.yellow,
                ),
              ),
              SizedBox(width: AppResponsive.value(context, 9)),
              Expanded(
                child: _ReviewMacroTile(
                  label: 'Fat',
                  amount: nutrition.fat,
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

class _ReviewMacroTile extends StatelessWidget {
  const _ReviewMacroTile({
    required this.label,
    required this.amount,
    required this.color,
  });

  final String label;
  final String amount;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$label $amount',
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
          borderRadius: BorderRadius.circular(AppResponsive.value(context, 18)),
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
            SizedBox(height: AppResponsive.value(context, 4)),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                amount,
                maxLines: 1,
                style: TextStyle(
                  fontSize: AppResponsive.font(context, 17),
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
