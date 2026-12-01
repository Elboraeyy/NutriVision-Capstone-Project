import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';

// Sections of the Food Diary screen, matching the Figma "View In diary" frame
// (206:7319) at the 390 reference width. See
// docs/figma/meals/view-in-diary/design-notes.md.

const double _kDiaryCardRadius = 30;

final NumberFormat _diaryNumberFormat = NumberFormat.decimalPattern();

/// Formats a whole number with grouping, for example `1,760`.
String formatDiaryNumber(int value) => _diaryNumberFormat.format(value);

/// Previous / next day switcher with the selected date in the middle. When
/// [onDateTap] is set the date itself is a button (for example to open a
/// calendar) and shows a small calendar icon.
class DiaryDateSwitcher extends StatelessWidget {
  const DiaryDateSwitcher({
    super.key,
    required this.date,
    required this.isToday,
    required this.onPrevious,
    required this.onNext,
    this.onDateTap,
  });

  final DateTime date;
  final bool isToday;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback? onDateTap;

  @override
  Widget build(BuildContext context) {
    final dateLabel = DateFormat('EEEE, MMM d').format(date);
    return Row(
      children: [
        _DiaryRoundButton(
          icon: Icons.chevron_left_rounded,
          label: 'Previous day',
          onTap: onPrevious,
        ),
        Expanded(
          child: _tappableDate(
            context,
            label: isToday ? '$dateLabel, today' : dateLabel,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (onDateTap != null) ...[
                        Icon(
                          Icons.calendar_month_rounded,
                          color: AppColors.green,
                          size: AppResponsive.value(context, 18),
                        ),
                        SizedBox(width: AppResponsive.value(context, 6)),
                      ],
                      Text(
                        dateLabel,
                        maxLines: 1,
                        style: TextStyle(
                          color: AppColors.darkGreen,
                          fontSize: AppResponsive.font(context, 16),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: AppResponsive.value(context, 2)),
                // Keeps the row height stable when "Today" is hidden.
                Text(
                  isToday ? 'Today' : ' ',
                  style: TextStyle(
                    color: AppColors.mutedGreen,
                    fontSize: AppResponsive.font(context, 12),
                  ),
                ),
              ],
            ),
          ),
        ),
        _DiaryRoundButton(
          icon: Icons.chevron_right_rounded,
          label: 'Next day',
          onTap: onNext,
        ),
      ],
    );
  }

  Widget _tappableDate(
    BuildContext context, {
    required String label,
    required Widget child,
  }) {
    final tap = onDateTap;
    if (tap == null) {
      return Semantics(label: label, excludeSemantics: true, child: child);
    }
    return Semantics(
      button: true,
      label: '$label. Choose a date',
      onTap: tap,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: tap,
          borderRadius: BorderRadius.circular(AppResponsive.value(context, 16)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}

class _DiaryRoundButton extends StatelessWidget {
  const _DiaryRoundButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final size = AppResponsive.value(context, 44);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: SizedBox(
        width: size + 4,
        height: size + 4,
        child: Center(
          child: Material(
            color: AppColors.cream,
            shape: const CircleBorder(
              side: BorderSide(color: AppColors.borderGreen),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: SizedBox(
                width: size,
                height: size,
                child: Icon(
                  icon,
                  color: AppColors.darkGreen,
                  size: AppResponsive.value(context, 24),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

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
  });

  final int consumedCalories;
  final double progress;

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
              child: CircularProgressIndicator(
                value: progress,
                strokeWidth: AppResponsive.value(context, 6),
                strokeCap: StrokeCap.round,
                backgroundColor: AppColors.trackGreen,
                color: AppColors.green,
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
                        color: AppColors.green,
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
      label: '$label $consumed of $goal grams',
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
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 3,
                backgroundColor: AppColors.green.withValues(alpha: .13),
                color: AppColors.green,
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
  });

  final String name;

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

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(
      AppResponsive.value(context, _kDiaryCardRadius),
    );
    final macros =
        '$proteinGrams g protein · $carbsGrams g carbs · $fatGrams g fat';
    return Semantics(
      button: true,
      label:
          '$name, $statusLabel, estimated ${formatDiaryNumber(calories)} '
          'kilocalories, $macros. Open meal details',
      excludeSemantics: true,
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
                    DiaryFoodImage(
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

/// Dark green AI meal suggestion card with an "Add to diary" action.
class DiaryAiSuggestionCard extends StatelessWidget {
  const DiaryAiSuggestionCard({
    super.key,
    required this.title,
    required this.description,
    required this.tag,
    required this.imageUrl,
    required this.calories,
    required this.proteinGrams,
    required this.carbsGrams,
    required this.fatGrams,
    required this.onTap,
    required this.onAddToDiary,
    this.onRefresh,
    this.refreshLabel = 'Suggest another meal',
  });

  final String title;
  final String description;
  final String tag;
  final String imageUrl;
  final int calories;
  final int proteinGrams;
  final int carbsGrams;
  final int fatGrams;
  final VoidCallback onTap;

  /// Null while the suggestion is being added, which disables the action.
  final VoidCallback? onAddToDiary;

  /// Optional lime "suggest another" circle at the bottom left (AI
  /// Conversation); hidden when null.
  final VoidCallback? onRefresh;
  final String refreshLabel;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(
      AppResponsive.value(context, _kDiaryCardRadius),
    );
    final photo = AppResponsive.value(context, 100);
    final gap = SizedBox(height: AppResponsive.value(context, 12));

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Ink(
          padding: EdgeInsets.all(AppResponsive.value(context, 20)),
          decoration: BoxDecoration(
            color: AppColors.green,
            borderRadius: radius,
          ),
          child: Stack(
            children: [
              Positioned(
                top: 0,
                right: 0,
                child: DiaryFoodImage(
                  imageUrl: imageUrl,
                  size: photo,
                  fallbackIcon: Icons.restaurant_menu_rounded,
                  fallbackColor: AppColors.lime,
                  fallbackBackground: AppColors.darkGreen,
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: EdgeInsets.only(right: photo + 8),
                    child: Wrap(
                      spacing: AppResponsive.value(context, 8),
                      runSpacing: AppResponsive.value(context, 6),
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'AI suggestion',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: AppResponsive.font(context, 12),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: AppResponsive.value(context, 10),
                            vertical: AppResponsive.value(context, 5),
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.lime,
                            borderRadius: BorderRadius.circular(100),
                          ),
                          child: Text(
                            tag,
                            style: TextStyle(
                              color: AppColors.green,
                              fontSize: AppResponsive.font(context, 11),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  gap,
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: AppResponsive.value(context, 64),
                    ),
                    child: Padding(
                      padding: EdgeInsets.only(right: photo - 4),
                      child: Text(
                        title,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: AppResponsive.font(context, 22),
                          fontWeight: FontWeight.w800,
                          height: 1.15,
                        ),
                      ),
                    ),
                  ),
                  gap,
                  Text(
                    description,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: AppResponsive.font(context, 13),
                      height: 1.5,
                    ),
                  ),
                  gap,
                  Text(
                    'Est. ${formatDiaryNumber(calories)} kcal · '
                    '$proteinGrams g protein\n'
                    '$carbsGrams g carbs · $fatGrams g fat',
                    style: TextStyle(
                      color: AppColors.softGreen,
                      fontSize: AppResponsive.font(context, 12),
                      height: 1.35,
                    ),
                  ),
                  gap,
                  if (onRefresh == null)
                    Align(
                      alignment: Alignment.centerRight,
                      child: _DiaryAddToDiaryButton(onPressed: onAddToDiary),
                    )
                  else
                    Row(
                      children: [
                        _DiaryRefreshButton(
                          label: refreshLabel,
                          onPressed: onRefresh!,
                        ),
                        const Spacer(),
                        _DiaryAddToDiaryButton(onPressed: onAddToDiary),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DiaryRefreshButton extends StatelessWidget {
  const _DiaryRefreshButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final size = AppResponsive.value(context, 40);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: SizedBox(
        width: AppResponsive.value(context, 44),
        height: AppResponsive.value(context, 44),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Material(
            color: AppColors.lime,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onPressed,
              child: SizedBox(
                width: size,
                height: size,
                child: Icon(
                  Icons.sync_rounded,
                  color: AppColors.green,
                  size: AppResponsive.value(context, 22),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DiaryAddToDiaryButton extends StatelessWidget {
  const _DiaryAddToDiaryButton({required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final circle = AppResponsive.value(context, 20);
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: 'Add to diary',
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(100),
          child: Ink(
            height: AppResponsive.value(context, 36),
            padding: EdgeInsets.only(
              left: AppResponsive.value(context, 18),
              right: AppResponsive.value(context, 8),
            ),
            decoration: BoxDecoration(
              color: onPressed == null
                  ? AppColors.lime.withValues(alpha: .6)
                  : AppColors.lime,
              borderRadius: BorderRadius.circular(100),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Add to diary',
                  style: TextStyle(
                    color: AppColors.green,
                    fontSize: AppResponsive.font(context, 12),
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(width: AppResponsive.value(context, 6)),
                Container(
                  width: circle,
                  height: circle,
                  decoration: const BoxDecoration(
                    color: AppColors.green,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.check_rounded,
                    color: AppColors.lime,
                    size: AppResponsive.value(context, 14),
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

/// Circular food photo with an icon fallback for meals without an image.
class DiaryFoodImage extends StatelessWidget {
  const DiaryFoodImage({
    super.key,
    required this.imageUrl,
    required this.size,
    required this.fallbackIcon,
    this.fallbackColor = AppColors.green,
    this.fallbackBackground = AppColors.cream,
  });

  final String imageUrl;
  final double size;
  final IconData fallbackIcon;
  final Color fallbackColor;
  final Color fallbackBackground;

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      color: fallbackBackground,
      alignment: Alignment.center,
      child: Icon(fallbackIcon, color: fallbackColor, size: size * .46),
    );
    Widget child = fallback;
    if (imageUrl.startsWith('http')) {
      child = Image.network(
        imageUrl,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
      );
    } else if (imageUrl.startsWith('assets/')) {
      child = Image.asset(
        imageUrl,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
      );
    }
    return ExcludeSemantics(
      child: SizedBox(
        width: size,
        height: size,
        child: ClipOval(child: child),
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
