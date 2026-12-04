import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/amount_left.dart';
import '../../../../core/theme/app_progress_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/widgets/app_food_image.dart';
import '../../../../core/widgets/app_motion.dart';

// Sections of the Food Diary screen, matching the Figma "View In diary" frame
// (206:7319) at the 390 reference width. See
// docs/figma/meals/view-in-diary/design-notes.md.

const double _kDiaryCardRadius = 30;

final NumberFormat _diaryNumberFormat = NumberFormat.decimalPattern();

/// Formats a whole number with grouping, for example `1,760`.
String formatDiaryNumber(int value) => _diaryNumberFormat.format(value);

/// Totals for the selected day, shown by [DiaryIntakeCard].
class DiaryIntake {
  const DiaryIntake({
    required this.consumedCalories,
    required this.goalCalories,
    required this.protein,
    required this.proteinGoal,
    required this.carbs,
    required this.carbsGoal,
    required this.fat,
    required this.fatGoal,
  });

  final int consumedCalories;
  final int goalCalories;
  final int protein;
  final int proteinGoal;
  final int carbs;
  final int carbsGoal;
  final int fat;
  final int fatGoal;

  double get caloriesProgress => goalCalories > 0
      ? (consumedCalories / goalCalories).clamp(0.0, 1.0)
      : 0.0;
}

/// "Daily intake" card: calorie ring, remaining calories and macro tiles.
class DiaryIntakeCard extends StatelessWidget {
  const DiaryIntakeCard({super.key, required this.intake});

  final DiaryIntake intake;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(AppResponsive.value(context, 14)),
      decoration: BoxDecoration(
        color: AppColors.surfaceGreen,
        borderRadius: BorderRadius.circular(
          AppResponsive.value(context, _kDiaryCardRadius),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Daily intake',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.darkGreen,
                    fontSize: AppResponsive.font(context, 16),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              SizedBox(width: AppResponsive.value(context, 8)),
              Text(
                'Logged food only',
                maxLines: 1,
                style: TextStyle(
                  color: AppColors.mutedGreen,
                  fontSize: AppResponsive.font(context, 12),
                ),
              ),
            ],
          ),
          SizedBox(height: AppResponsive.value(context, 8)),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _DiaryCaloriesRing(
                  consumedCalories: intake.consumedCalories,
                  progress: intake.caloriesProgress,
                  color: AppProgressColors.of(
                    intake.consumedCalories,
                    intake.goalCalories,
                  ),
                  textColor: AppProgressColors.textOf(
                    intake.consumedCalories,
                    intake.goalCalories,
                  ),
                ),
                SizedBox(width: AppResponsive.value(context, 16)),
                _DiaryCalorieBalance(intake: intake),
              ],
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 8)),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _DiaryMacroTile(
                  label: 'Protein',
                  consumed: intake.protein,
                  goal: intake.proteinGoal,
                  color: AppColors.softGreen,
                ),
              ),
              SizedBox(width: AppResponsive.value(context, 8)),
              Expanded(
                child: _DiaryMacroTile(
                  label: 'Carbs',
                  consumed: intake.carbs,
                  goal: intake.carbsGoal,
                  color: AppColors.yellow,
                ),
              ),
              SizedBox(width: AppResponsive.value(context, 8)),
              Expanded(
                child: _DiaryMacroTile(
                  label: 'Fat',
                  consumed: intake.fat,
                  goal: intake.fatGoal,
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

class _DiaryCaloriesRing extends StatelessWidget {
  const _DiaryCaloriesRing({
    required this.consumedCalories,
    required this.progress,
    required this.color,
    required this.textColor,
  });

  final int consumedCalories;
  final double progress;

  /// Ring and number colours by how close the day is to its goal (owner
  /// report, 2026-12-03); the number uses the darker text shade.
  final Color color;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    final size = AppResponsive.value(context, 118);
    return Semantics(
      label:
          '${formatDiaryNumber(consumedCalories)} kilocalories consumed, '
          '${(progress * 100).round()} percent of goal',
      excludeSemantics: true,
      child: SizedBox(
        width: AppResponsive.value(context, 144),
        height: AppResponsive.value(context, 120),
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              width: size,
              height: size,
              child: AppAnimatedProgress(
                value: progress,
                builder: (context, animated) => CircularProgressIndicator(
                  value: animated,
                  strokeWidth: AppResponsive.value(context, 6),
                  strokeCap: StrokeCap.round,
                  backgroundColor: AppColors.trackGreen,
                  color: color,
                ),
              ),
            ),
            SizedBox(
              width: size * .78,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      formatDiaryNumber(consumedCalories),
                      style: TextStyle(
                        color: textColor,
                        fontSize: AppResponsive.font(context, 32),
                        fontWeight: FontWeight.w800,
                        height: 1.1,
                      ),
                    ),
                    Text(
                      'kcal consumed',
                      style: TextStyle(
                        color: AppColors.mutedGreen,
                        fontSize: AppResponsive.font(context, 10),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DiaryCalorieBalance extends StatelessWidget {
  const _DiaryCalorieBalance({required this.intake});

  final DiaryIntake intake;

  @override
  Widget build(BuildContext context) {
    final difference = intake.goalCalories - intake.consumedCalories;
    final over = difference < 0;
    final smallText = TextStyle(
      color: AppColors.mutedGreen,
      fontSize: AppResponsive.font(context, 12),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: formatDiaryNumber(difference.abs()),
                style: TextStyle(
                  fontSize: AppResponsive.font(context, 28),
                  fontWeight: FontWeight.w800,
                ),
              ),
              TextSpan(
                text: ' kcal',
                style: TextStyle(
                  fontSize: AppResponsive.font(context, 28),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          style: const TextStyle(color: AppColors.green),
        ),
        SizedBox(height: AppResponsive.value(context, 4)),
        Text(over ? 'over goal' : 'remaining', style: smallText),
        SizedBox(height: AppResponsive.value(context, 4)),
        Text(
          'Goal ${formatDiaryNumber(intake.goalCalories)} kcal',
          style: smallText.copyWith(color: AppColors.darkGreen),
        ),
      ],
    );
  }
}

class _DiaryMacroTile extends StatelessWidget {
  const _DiaryMacroTile({
    required this.label,
    required this.consumed,
    required this.goal,
    required this.color,
  });

  final String label;
  final int consumed;
  final int goal;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final progress = goal > 0 ? (consumed / goal).clamp(0.0, 1.0) : 0.0;
    final textStyle = TextStyle(
      color: AppColors.darkGreen,
      fontSize: AppResponsive.font(context, 12),
    );
    return Semantics(
      label:
          '$label $consumed of $goal grams, ${amountLeftLabel(consumed, goal)}',
      excludeSemantics: true,
      child: Container(
        padding: EdgeInsets.all(AppResponsive.value(context, 8)),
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
              style: textStyle,
            ),
            SizedBox(height: AppResponsive.value(context, 5)),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                '$consumed / $goal g',
                maxLines: 1,
                style: textStyle.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            SizedBox(height: AppResponsive.value(context, 5)),
            ClipRRect(
              borderRadius: BorderRadius.circular(100),
              child: AppAnimatedProgress(
                value: progress,
                builder: (context, animated) => LinearProgressIndicator(
                  value: animated,
                  minHeight: 3,
                  backgroundColor: AppColors.green.withValues(alpha: .13),
                  color: AppProgressColors.of(consumed, goal),
                ),
              ),
            ),
            SizedBox(height: AppResponsive.value(context, 4)),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                amountLeftLabel(consumed, goal),
                maxLines: 1,
                style: textStyle.copyWith(
                  color: AppColors.mutedGreen,
                  fontSize: AppResponsive.font(context, 10.5),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Section title with an "Add food" action that logs to this meal slot.
class DiarySectionHeader extends StatelessWidget {
  const DiarySectionHeader({
    super.key,
    required this.title,
    required this.onAdd,
  });

  final String title;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColors.darkGreen,
                fontSize: AppResponsive.font(context, 20),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
        Semantics(
          button: true,
          label: 'Add food to $title',
          excludeSemantics: true,
          child: InkWell(
            onTap: onAdd,
            borderRadius: BorderRadius.circular(100),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: AppResponsive.value(context, 6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.add_rounded,
                      color: AppColors.green,
                      size: AppResponsive.value(context, 18),
                    ),
                    SizedBox(width: AppResponsive.value(context, 4)),
                    Text(
                      'Add food',
                      style: TextStyle(
                        color: AppColors.green,
                        fontSize: AppResponsive.font(context, 13),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A logged meal inside a diary section; opens the meal details.
class DiaryMealCard extends StatelessWidget {
  const DiaryMealCard({
    super.key,
    required this.name,
    required this.statusLabel,
    required this.calories,
    required this.proteinGrams,
    required this.carbsGrams,
    required this.fatGrams,
    required this.imageUrl,
    required this.fallbackIcon,
    required this.color,
    required this.onTap,
    this.onDelete,
  });

  final String name;

  /// Deletes the meal; offered to screen readers, which cannot swipe.
  final VoidCallback? onDelete;

  /// For example "Eaten · 8:15 AM".
  final String statusLabel;
  final int calories;
  final int proteinGrams;
  final int carbsGrams;
  final int fatGrams;
  final String imageUrl;
  final IconData fallbackIcon;
  final Color color;
  final VoidCallback onTap;

  /// The card's corner radius, shared by the swipe-to-delete clip.
  static BorderRadius borderRadius(BuildContext context) =>
      BorderRadius.circular(AppResponsive.value(context, _kDiaryCardRadius));

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius(context);
    final macros =
        '$proteinGrams g protein · $carbsGrams g carbs · $fatGrams g fat';
    return AppPressable(
      scale: .98,
      child: Semantics(
        button: true,
        label:
            '$name, $statusLabel, estimated ${formatDiaryNumber(calories)} '
            'kilocalories, $macros. Open meal details',
        excludeSemantics: true,
        customSemanticsActions: onDelete == null
            ? null
            : {const CustomSemanticsAction(label: 'Delete'): onDelete!},
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            child: Ink(
              padding: EdgeInsets.fromLTRB(
                AppResponsive.value(context, 16),
                AppResponsive.value(context, 14),
                AppResponsive.value(context, 16),
                AppResponsive.value(context, 12),
              ),
              decoration: BoxDecoration(color: color, borderRadius: radius),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      AppFoodImage(
                        imageUrl: imageUrl,
                        size: AppResponsive.value(context, 52),
                        fallbackIcon: fallbackIcon,
                      ),
                      SizedBox(width: AppResponsive.value(context, 12)),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              statusLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppColors.mutedGreen,
                                fontSize: AppResponsive.font(context, 12),
                              ),
                            ),
                            SizedBox(height: AppResponsive.value(context, 3)),
                            Text(
                              name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppColors.darkGreen,
                                fontSize: AppResponsive.font(context, 15),
                                fontWeight: FontWeight.w800,
                                height: 1.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(width: AppResponsive.value(context, 8)),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.darkGreen,
                        size: AppResponsive.value(context, 22),
                      ),
                    ],
                  ),
                  SizedBox(height: AppResponsive.value(context, 10)),
                  Text(
                    'Est. ${formatDiaryNumber(calories)} kcal',
                    style: TextStyle(
                      color: AppColors.darkGreen,
                      fontSize: AppResponsive.font(context, 15),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(height: AppResponsive.value(context, 10)),
                  Text(
                    macros,
                    style: TextStyle(
                      color: AppColors.darkGreen,
                      fontSize: AppResponsive.font(context, 12.5),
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

/// Message shown for a meal slot with nothing logged; tapping it adds food.
class DiaryEmptySlot extends StatelessWidget {
  const DiaryEmptySlot({
    super.key,
    required this.title,
    required this.message,
    required this.onAdd,
  });

  final String title;
  final String message;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$title. $message Add food',
      excludeSemantics: true,
      child: InkWell(
        onTap: onAdd,
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 16)),
        child: Padding(
          padding: EdgeInsets.symmetric(
            vertical: AppResponsive.value(context, 4),
          ),
          child: SizedBox(
            width: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: AppColors.darkGreen,
                    fontSize: AppResponsive.font(context, 15),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: AppResponsive.value(context, 6)),
                Text(
                  message,
                  style: TextStyle(
                    color: AppColors.mutedGreen,
                    fontSize: AppResponsive.font(context, 13),
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Small explanatory text under the diary content.
class DiaryFootnote extends StatelessWidget {
  const DiaryFootnote({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        color: AppColors.mutedGreen,
        fontSize: AppResponsive.font(context, 12),
        height: 1.45,
      ),
    );
  }
}

/// Swipe a diary meal card left to delete it (owner request, 2026-12-03).
/// The card keeps its own rounded shape; a separate red rounded pill grows on
/// the right as the card slides, with a small gap between them (owner report,
/// 2026-12-04: the red showed in the card's corners).
class DiarySwipeToDelete extends StatefulWidget {
  const DiarySwipeToDelete({
    super.key,
    required this.dismissKey,
    required this.onDelete,
    required this.child,
  });

  final Key dismissKey;
  final VoidCallback onDelete;
  final Widget child;

  @override
  State<DiarySwipeToDelete> createState() => _DiarySwipeToDeleteState();
}

class _DiarySwipeToDeleteState extends State<DiarySwipeToDelete> {
  /// How far the card has slid, from 0 to 1 of its width.
  double _progress = 0;

  @override
  Widget build(BuildContext context) {
    final gap = AppResponsive.value(context, 8);
    return Dismissible(
      key: widget.dismissKey,
      direction: DismissDirection.endToStart,
      onUpdate: (details) {
        if (details.progress != _progress) {
          setState(() => _progress = details.progress);
        }
      },
      onDismissed: (_) => widget.onDelete(),
      background: LayoutBuilder(
        builder: (context, constraints) {
          final width = (constraints.maxWidth * _progress - gap).clamp(
            0.0,
            constraints.maxWidth,
          );
          return Align(
            alignment: Alignment.centerRight,
            child: SizedBox(
              width: width,
              height: double.infinity,
              child: width <= 0 ? null : const DiaryDeleteBackground(),
            ),
          );
        },
      ),
      child: widget.child,
    );
  }
}

/// The red rounded "Delete" pill revealed by [DiarySwipeToDelete].
class DiaryDeleteBackground extends StatelessWidget {
  const DiaryDeleteBackground({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.errorRed,
        borderRadius: DiaryMealCard.borderRadius(context),
      ),
      // Narrow while the swipe starts: the label scales down to fit.
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: AppResponsive.value(context, 12),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Delete',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: AppResponsive.font(context, 14),
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(width: AppResponsive.value(context, 8)),
              Icon(
                Icons.delete_outline_rounded,
                color: Colors.white,
                size: AppResponsive.value(context, 22),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
