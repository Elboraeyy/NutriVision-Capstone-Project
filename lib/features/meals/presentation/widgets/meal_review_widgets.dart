import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../domain/entities/meal_food_item.dart';
import '../../domain/entities/meal_nutrition.dart';

class MealReviewHeader extends StatelessWidget {
  const MealReviewHeader({
    super.key,
    required this.headerHeight,
    this.isEditing = false,
    this.isScan = true,
  });

  final double headerHeight;
  final bool isEditing;
  final bool isScan;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final badgeLabel = isEditing
        ? 'EDIT MEAL'
        : isScan
        ? 'AI REVIEW'
        : 'MANUAL LOG';
    final title = isEditing ? 'Update your meal' : 'Make it your meal';
    final subtitle = isEditing
        ? 'Changes update Diary, Home & Progress'
        : isScan
        ? 'AI results & review · Not yet in your diary'
        : 'Add foods and portions · Not yet in your diary';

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
                      isScan
                          ? Icons.auto_awesome_rounded
                          : Icons.edit_note_rounded,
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
                    title,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: AppResponsive.font(context, 26),
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      height: 1.15,
                    ),
                  ),
                ),
                SizedBox(height: AppResponsive.value(context, 4)),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: AppResponsive.font(context, 13),
                    color: AppColors.softGreen,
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

class MealInfoCard extends StatelessWidget {
  const MealInfoCard({
    super.key,
    required this.mealName,
    required this.category,
    required this.timeLabel,
    required this.imageUrl,
    this.onEditName,
    this.onSelectCategory,
    this.onSelectTime,
  });

  final String mealName;
  final String category;
  final String timeLabel;
  final String imageUrl;
  final VoidCallback? onEditName;
  final VoidCallback? onSelectCategory;
  final VoidCallback? onSelectTime;

  Widget _buildThumbnail(BuildContext context) {
    final size = AppResponsive.value(context, 68);
    if (imageUrl.isEmpty) {
      return Container(
        width: size,
        height: size,
        color: AppColors.softGreen,
        child: Icon(
          Icons.restaurant_rounded,
          size: AppResponsive.value(context, 30),
          color: AppColors.green,
        ),
      );
    }
    if (imageUrl.startsWith('http')) {
      return Image.network(
        imageUrl,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => Container(
          width: size,
          height: size,
          color: AppColors.softGreen,
          child: Icon(
            Icons.restaurant_rounded,
            size: AppResponsive.value(context, 30),
            color: AppColors.green,
          ),
        ),
      );
    }
    return Image.asset(
      imageUrl,
      width: size,
      height: size,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => Container(
        width: size,
        height: size,
        color: AppColors.softGreen,
        child: Icon(
          Icons.restaurant_rounded,
          size: AppResponsive.value(context, 30),
          color: AppColors.green,
        ),
      ),
    );
  }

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
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(
                  AppResponsive.value(context, 18),
                ),
                child: _buildThumbnail(context),
              ),
              SizedBox(width: AppResponsive.value(context, 14)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Meal name',
                      style: TextStyle(
                        fontSize: AppResponsive.font(context, 11),
                        color: AppColors.mutedGreen,
                      ),
                    ),
                    SizedBox(height: AppResponsive.value(context, 4)),
                    InkWell(
                      onTap: onEditName,
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: AppResponsive.value(context, 10),
                          vertical: AppResponsive.value(context, 8),
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.cream,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.borderGreen),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                mealName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: AppResponsive.font(context, 14),
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.darkGreen,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.edit_outlined,
                              size: AppResponsive.value(context, 16),
                              color: AppColors.darkGreen,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: AppResponsive.value(context, 12)),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: onSelectCategory,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: AppResponsive.value(context, 10),
                      vertical: AppResponsive.value(context, 8),
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.cream,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.borderGreen),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.lunch_dining_rounded,
                          size: AppResponsive.value(context, 15),
                          color: AppColors.darkGreen,
                        ),
                        SizedBox(width: AppResponsive.value(context, 6)),
                        Expanded(
                          child: Text(
                            category,
                            style: TextStyle(
                              color: AppColors.darkGreen,
                              fontSize: AppResponsive.font(context, 13),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.keyboard_arrow_down,
                          size: AppResponsive.value(context, 18),
                          color: AppColors.darkGreen,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              SizedBox(width: AppResponsive.value(context, 8)),
              Expanded(
                child: InkWell(
                  onTap: onSelectTime,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: AppResponsive.value(context, 10),
                      vertical: AppResponsive.value(context, 8),
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.cream,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.borderGreen),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.schedule_rounded,
                          size: AppResponsive.value(context, 15),
                          color: AppColors.darkGreen,
                        ),
                        SizedBox(width: AppResponsive.value(context, 6)),
                        Expanded(
                          child: Text(
                            timeLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.darkGreen,
                              fontSize: AppResponsive.font(context, 12),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.edit_outlined,
                          size: AppResponsive.value(context, 15),
                          color: AppColors.darkGreen,
                        ),
                      ],
                    ),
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
    final warning = item.warning;
    return Container(
      padding: EdgeInsets.all(AppResponsive.value(context, 12)),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 18)),
        border: Border.all(
          color: warning ? AppColors.yellow : AppColors.softGreen,
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.darkGreen.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: AppResponsive.value(context, 8),
                height: AppResponsive.value(context, 8),
                decoration: BoxDecoration(
                  color: warning ? AppColors.yellow : AppColors.lime,
                  shape: BoxShape.circle,
                ),
              ),
              SizedBox(width: AppResponsive.value(context, 8)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppResponsive.font(context, 14),
                        fontWeight: FontWeight.w700,
                        color: AppColors.darkGreen,
                      ),
                    ),
                    Text(
                      '${item.calculatedCalories} kcal · '
                      '${item.calculatedProtein.round()}g P · '
                      '${item.calculatedCarbs.round()}g C · '
                      '${item.calculatedFat.round()}g F',
                      style: TextStyle(
                        fontSize: AppResponsive.font(context, 10.5),
                        color: AppColors.mutedGreen,
                      ),
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: onEditFood,
                borderRadius: BorderRadius.circular(20),
                child: Padding(
                  padding: EdgeInsets.all(AppResponsive.value(context, 4)),
                  child: Icon(
                    Icons.edit_outlined,
                    color: AppColors.mutedGreen,
                    size: AppResponsive.value(context, 16),
                  ),
                ),
              ),
              SizedBox(width: AppResponsive.value(context, 4)),
              InkWell(
                onTap: onDelete,
                borderRadius: BorderRadius.circular(20),
                child: Padding(
                  padding: EdgeInsets.all(AppResponsive.value(context, 4)),
                  child: Icon(
                    Icons.delete_outline_rounded,
                    color: Colors.red.shade300,
                    size: AppResponsive.value(context, 18),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: AppResponsive.value(context, 8)),
          Row(
            children: [
              Expanded(
                child: Text(
                  warning ? 'Est. portion · check' : 'Est. portion',
                  style: TextStyle(
                    fontSize: AppResponsive.font(context, 11),
                    color: warning
                        ? const Color(0xFF946200)
                        : AppColors.mutedGreen,
                    fontWeight: warning ? FontWeight.w600 : FontWeight.normal,
                  ),
                ),
              ),
              InkWell(
                onTap: onEditAmount,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: AppResponsive.value(context, 65),
                  height: AppResponsive.value(context, 34),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.cream,
                    border: Border.all(color: AppColors.borderGreen),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    item.amount,
                    style: TextStyle(
                      fontSize: AppResponsive.font(context, 14),
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkGreen,
                    ),
                  ),
                ),
              ),
              SizedBox(width: AppResponsive.value(context, 6)),
              InkWell(
                onTap: onSelectUnit,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: AppResponsive.value(context, 64),
                  height: AppResponsive.value(context, 34),
                  decoration: BoxDecoration(
                    color: AppColors.cream,
                    border: Border.all(color: AppColors.borderGreen),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          item.unit,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: AppResponsive.font(context, 12),
                            fontWeight: FontWeight.w600,
                            color: AppColors.darkGreen,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.keyboard_arrow_down,
                        size: AppResponsive.value(context, 15),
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
      padding: EdgeInsets.all(AppResponsive.value(context, 12)),
      decoration: BoxDecoration(
        color: AppColors.yellow,
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 16)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.warning_amber_rounded,
            color: AppColors.darkGreen,
            size: AppResponsive.value(context, 20),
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
                SizedBox(height: AppResponsive.value(context, 3)),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: AppResponsive.font(context, 12),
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

class MealNutritionBreakdown extends StatelessWidget {
  const MealNutritionBreakdown({super.key, required this.nutrition});

  final MealNutrition nutrition;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(AppResponsive.value(context, 15)),
      decoration: BoxDecoration(
        color: AppColors.softGreen,
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 22)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Estimated nutrition',
                  style: TextStyle(
                    fontSize: AppResponsive.font(context, 15),
                    fontWeight: FontWeight.w800,
                    color: AppColors.darkGreen,
                  ),
                ),
              ),
              Text(
                '${nutrition.calories}',
                style: TextStyle(
                  fontSize: AppResponsive.font(context, 28),
                  fontWeight: FontWeight.w800,
                  color: AppColors.darkGreen,
                  height: 1,
                ),
              ),
              SizedBox(width: AppResponsive.value(context, 4)),
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'kcal',
                  style: TextStyle(
                    fontSize: AppResponsive.font(context, 11),
                    color: AppColors.mutedGreen,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: AppResponsive.value(context, 12)),
          Row(
            children: [
              Expanded(
                child: _ReviewMacroPill(
                  label: 'Protein',
                  amount: nutrition.protein,
                  color: AppColors.cream,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ReviewMacroPill(
                  label: 'Carbs',
                  amount: nutrition.carbs,
                  color: AppColors.yellow,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ReviewMacroPill(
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

class _ReviewMacroPill extends StatelessWidget {
  const _ReviewMacroPill({
    required this.label,
    required this.amount,
    required this.color,
  });

  final String label;
  final String amount;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: AppResponsive.value(context, 8),
        vertical: AppResponsive.value(context, 10),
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
              amount,
              style: TextStyle(
                fontSize: AppResponsive.font(context, 15),
                fontWeight: FontWeight.w800,
                color: AppColors.darkGreen,
              ),
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 2)),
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

class ConfirmSaveButton extends StatelessWidget {
  const ConfirmSaveButton({
    super.key,
    required this.onPressed,
    this.label = 'Confirm & save',
  });

  final VoidCallback onPressed;
  final String label;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: AppResponsive.value(context, 50),
      child: ElevatedButton(
        onPressed: onPressed,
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
                label,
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
                size: AppResponsive.value(context, 20),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
