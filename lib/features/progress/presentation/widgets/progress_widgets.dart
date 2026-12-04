import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_progress_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../domain/entities/insight_summary.dart';
import '../../domain/entities/nutrient_comparison.dart';
import '../../domain/entities/nutrition_tip.dart';
import '../../domain/entities/weekly_nutrient_day.dart';
import '../../../../core/utils/calendar_days.dart';
import '../../../../core/widgets/app_motion.dart';
import 'dart:typed_data';
import '../../../../core/widgets/app_avatar.dart';
import '../../../profile/presentation/bloc/profile_identity_bloc.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

// Progress tab sections, matching the Figma "Progress" frame (206:6306) at
// the 390 reference width. See docs/figma/progress/progress/design-notes.md.

String _formatNumber(int value) => NumberFormat.decimalPattern().format(value);

/// "Oct 8–14", or "Oct 30–Nov 5" across months; a single day reads "Oct 14".
String progressDateSpan(DateTime start, DateTime end) {
  final month = DateFormat('MMM d');
  if (DateUtils.isSameDay(start, end)) return month.format(end);
  final endLabel = start.month == end.month && start.year == end.year
      ? '${end.day}'
      : month.format(end);
  return '${month.format(start)}–$endLabel';
}

/// Green Progress / Insights header backdrop: "NutriVision" (or a back link),
/// the profile avatar, title, subtitle and an optional [bottom] widget (the
/// Insights period pill). It scrolls with the content; on Progress the
/// Today's nutrition card overlaps its lower part.
class ProgressTabHeader extends StatelessWidget {
  const ProgressTabHeader({
    super.key,
    required this.subtitle,
    required this.onProfileTap,
    this.title = 'Your progress.',
    this.bodyHeight = height,
    this.textHeight = cardTop - 4 - 10,
    this.backLabel,
    this.onBack,
    this.bottom,
  });

  /// Backdrop height below the status bar at the 390 reference width.
  static const double height = 150;

  /// Top of the Today's nutrition card below the status bar.
  static const double cardTop = 107;

  final String title;
  final String subtitle;
  final VoidCallback onProfileTap;

  /// Backdrop height below the status bar at the 390 reference width.
  final double bodyHeight;

  /// Height of the text block (top row, title, subtitle).
  final double textHeight;

  /// Shows a back link labelled [backLabel] instead of "NutriVision" when
  /// [onBack] is set.
  final String? backLabel;
  final VoidCallback? onBack;

  /// Placed under the text block inside the backdrop.
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    final topInset = MediaQuery.paddingOf(context).top;
    final radius = Radius.circular(v(64));
    final labelStyle = TextStyle(
      color: Colors.white,
      fontSize: AppResponsive.font(context, 15),
      fontWeight: FontWeight.w700,
    );
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: Container(
        width: double.infinity,
        height: topInset + v(bodyHeight),
        padding: EdgeInsets.fromLTRB(v(20), topInset + v(4), v(20), 0),
        alignment: Alignment.topLeft,
        decoration: BoxDecoration(
          color: AppColors.green,
          borderRadius: BorderRadius.only(
            bottomLeft: radius,
            bottomRight: radius,
          ),
        ),
        child: _content(context, labelStyle),
      ),
    );
  }

  Widget _content(BuildContext context, TextStyle labelStyle) {
    double v(double base) => AppResponsive.value(context, base);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: v(textHeight),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: onBack == null
                        ? Text(
                            'NutriVision',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: labelStyle,
                          )
                        : Align(
                            alignment: Alignment.centerLeft,
                            child: Semantics(
                              button: true,
                              label:
                                  'Back to ${backLabel ?? 'previous screen'}',
                              excludeSemantics: true,
                              child: InkWell(
                                onTap: onBack,
                                borderRadius: BorderRadius.circular(v(20)),
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(minHeight: v(40)),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.chevron_left_rounded,
                                        color: Colors.white,
                                        size: v(22),
                                      ),
                                      SizedBox(width: v(4)),
                                      Text(
                                        backLabel ?? 'Back',
                                        style: labelStyle,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                  ),
                  _ProgressAvatarButton(onTap: onProfileTap),
                ],
              ),
              Expanded(
                child: Align(
                  alignment: Alignment.bottomLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.bottomLeft,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            title,
                            maxLines: 1,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: AppResponsive.font(context, 30),
                              fontWeight: FontWeight.w800,
                              height: 1.15,
                            ),
                          ),
                        ),
                        SizedBox(height: v(2)),
                        Text(
                          subtitle,
                          maxLines: 1,
                          style: TextStyle(
                            color: AppColors.softGreen,
                            fontSize: AppResponsive.font(context, 14),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (bottom != null) ...[SizedBox(height: v(10)), bottom!],
      ],
    );
  }
}

class _ProgressAvatarButton extends StatelessWidget {
  const _ProgressAvatarButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final size = AppResponsive.value(context, 40);
    return Semantics(
      button: true,
      label: 'Open profile',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        // The user's photo when they added one (owner request, 2026-12-04).
        child: AppAvatar(
          size: size,
          photo: _maybePhoto(context),
          borderColor: Colors.white,
          borderWidth: 2,
        ),
      ),
    );
  }
}

TextStyle _cardTitleStyle(BuildContext context) => TextStyle(
  color: AppColors.darkGreen,
  fontSize: AppResponsive.font(context, 20),
  fontWeight: FontWeight.w800,
);

/// Rounded progress bar on the light track: dark green while far from the
/// target, then amber, orange, and red over it ([AppProgressColors]).
class _NutrientBar extends StatelessWidget {
  const _NutrientBar({
    required this.value,
    required this.target,
    this.height = 8,
  });

  final num value;
  final num target;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppResponsive.value(context, 8)),
      child: AppAnimatedProgress(
        value: target <= 0 ? 0 : (value / target).clamp(0.0, 1.0).toDouble(),
        builder: (context, animated) => LinearProgressIndicator(
          value: animated,
          minHeight: AppResponsive.value(context, height),
          backgroundColor: AppColors.trackGreen,
          valueColor: AlwaysStoppedAnimation(
            AppProgressColors.of(value, target, base: AppColors.darkGreen),
          ),
        ),
      ),
    );
  }
}

/// "Today's nutrition" card: calories and macros against their targets.
class TodayNutritionCard extends StatelessWidget {
  const TodayNutritionCard({
    super.key,
    required this.comparisons,
    required this.dateLabel,
    this.title = 'Today’s nutrition',
    this.chipLabel = 'Daily',
    this.valueSuffix = 'logged',
    this.showRemaining = false,
    this.footnote =
        'Food values may include estimates. Suggested meals are not '
        'included.',
  });

  final List<NutrientComparison> comparisons;

  /// "Wednesday, Oct 14 · From logged food".
  final String dateLabel;
  final String title;
  final String chipLabel;

  /// "logged" in "1,240 kcal logged".
  final String valueSuffix;

  /// Captions read "760 kcal remaining" instead of "0 kcal" (Insights).
  final bool showRemaining;
  final String footnote;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(v(18), v(18), v(18), v(20)),
      decoration: BoxDecoration(
        color: AppColors.surfaceGreen,
        borderRadius: BorderRadius.circular(v(30)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(title, style: _cardTitleStyle(context)),
                ),
              ),
              SizedBox(width: v(8)),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: v(14),
                  vertical: v(6),
                ),
                decoration: BoxDecoration(
                  color: AppColors.lime,
                  borderRadius: BorderRadius.circular(v(20)),
                ),
                child: Text(
                  chipLabel,
                  style: TextStyle(
                    color: AppColors.darkGreen,
                    fontSize: AppResponsive.font(context, 14),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: v(10)),
          Text(
            dateLabel,
            style: TextStyle(
              color: AppColors.mutedGreen,
              fontSize: AppResponsive.font(context, 14),
            ),
          ),
          for (final comparison in comparisons) ...[
            SizedBox(height: v(16)),
            _TodayNutrientRow(
              comparison: comparison,
              valueSuffix: valueSuffix,
              showRemaining: showRemaining,
            ),
          ],
          SizedBox(height: v(18)),
          Text(
            footnote,
            style: TextStyle(
              color: AppColors.mutedGreen,
              fontSize: AppResponsive.font(context, 14),
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _TodayNutrientRow extends StatelessWidget {
  const _TodayNutrientRow({
    required this.comparison,
    required this.valueSuffix,
    required this.showRemaining,
  });

  final NutrientComparison comparison;
  final String valueSuffix;
  final bool showRemaining;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    final unit = comparison.unit;
    final logged = '${_formatNumber(comparison.consumed)} $unit $valueSuffix';
    final target = 'Target ${_formatNumber(comparison.target)} $unit';
    // Over the target it says how far over (owner request, 2026-12-03).
    final over = comparison.consumed - comparison.target;
    final caption = over > 0 && comparison.target > 0
        ? '${_formatNumber(over)} $unit over'
        : showRemaining
        ? '${_formatNumber(comparison.remaining)} $unit remaining'
        : '0 $unit';
    final rangeStyle = TextStyle(
      color: AppColors.mutedGreen,
      fontSize: AppResponsive.font(context, 13),
    );
    return Semantics(
      label:
          '${comparison.label}, $logged of ${_formatNumber(comparison.target)} '
          '$unit target, ${comparison.percentage} percent',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    comparison.label,
                    maxLines: 1,
                    style: TextStyle(
                      color: AppColors.darkGreen,
                      fontSize: AppResponsive.font(context, 16),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              SizedBox(width: v(8)),
              Flexible(
                child: Text(
                  logged,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: AppColors.darkGreen,
                    fontSize: AppResponsive.font(context, 15),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: v(10)),
          _NutrientBar(value: comparison.consumed, target: comparison.target),
          SizedBox(height: v(10)),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Flexible(child: Text(caption, style: rangeStyle)),
              SizedBox(width: v(8)),
              Flexible(
                child: Text(
                  target,
                  textAlign: TextAlign.right,
                  style: rangeStyle,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// "This week" card: the six earlier days (a dash means no data) and today
/// with a progress bar for each nutrient.
class WeeklyProgressCard extends StatelessWidget {
  const WeeklyProgressCard({
    super.key,
    required this.comparisons,
    required this.days,
    required this.today,
  });

  final List<NutrientComparison> comparisons;

  /// The last seven days, oldest first, ending with today.
  final List<WeeklyNutrientDay> days;
  final DateTime today;

  static const _rowLabels = {
    'calories': 'Calories (kcal)',
    'protein': 'Protein (g)',
    'carbs': 'Carbs (g)',
    'fat': 'Fat (g)',
  };

  String get _rangeLabel =>
      progressDateSpan(CalendarDays.add(today, -(days.length - 1)), today);

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    final earlier = days.where((d) => !d.isToday).toList();
    final todayDay = days.lastWhere(
      (d) => d.isToday,
      orElse: () => const WeeklyNutrientDay(
        shortDay: 'Today',
        isToday: true,
        hasData: false,
      ),
    );
    final dates = [
      for (var i = earlier.length; i >= 1; i--) CalendarDays.add(today, -i),
    ];
    final anyEarlierData = earlier.any((d) => d.hasData);
    final mutedStyle = TextStyle(
      color: AppColors.mutedGreen,
      fontSize: AppResponsive.font(context, 13),
    );

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(v(18), v(20), v(18), v(20)),
      decoration: BoxDecoration(
        color: AppColors.surfaceGreen,
        borderRadius: BorderRadius.circular(v(30)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text('This week', style: _cardTitleStyle(context)),
                ),
              ),
              Text(
                _rangeLabel,
                style: TextStyle(
                  color: AppColors.darkGreen,
                  fontSize: AppResponsive.font(context, 15),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          SizedBox(height: v(16)),
          ExcludeSemantics(
            child: _WeekGridRow(
              label: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  'Day in ${DateFormat('MMMM').format(today)}',
                  maxLines: 1,
                  style: mutedStyle,
                ),
              ),
              cells: [
                for (final date in dates)
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: v(1.5)),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '${date.day}',
                        maxLines: 1,
                        style: mutedStyle,
                      ),
                    ),
                  ),
              ],
              today: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  '${today.day} · Today',
                  maxLines: 1,
                  style: TextStyle(
                    color: AppColors.darkGreen,
                    fontSize: AppResponsive.font(context, 13),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
          for (final comparison in comparisons) ...[
            SizedBox(height: v(14)),
            _WeeklyNutrientRow(
              label: _rowLabels[comparison.id] ?? comparison.label,
              comparison: comparison,
              earlier: earlier,
              today: todayDay,
            ),
          ],
          SizedBox(height: v(16)),
          Text(
            anyEarlierData
                ? '— No data, not zero. Days fill in as you log meals.'
                : '— No data, not zero. Only today is available; weekly '
                      'trends need more logged days.',
            style: TextStyle(
              color: AppColors.mutedGreen,
              fontSize: AppResponsive.font(context, 14),
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

/// Shared column layout of the weekly grid: label, six day cells, today.
class _WeekGridRow extends StatelessWidget {
  const _WeekGridRow({
    required this.label,
    required this.cells,
    required this.today,
  });

  final Widget label;
  final List<Widget> cells;
  final Widget today;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(width: v(104), child: label),
        SizedBox(width: v(6)),
        for (final cell in cells) Expanded(child: cell),
        SizedBox(width: v(10)),
        SizedBox(width: v(84), child: today),
      ],
    );
  }
}

class _WeeklyNutrientRow extends StatelessWidget {
  const _WeeklyNutrientRow({
    required this.label,
    required this.comparison,
    required this.earlier,
    required this.today,
  });

  final String label;
  final NutrientComparison comparison;
  final List<WeeklyNutrientDay> earlier;
  final WeeklyNutrientDay today;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    final unit = comparison.unit;
    final target = comparison.target;
    final todayValue = today.valueForNutrient(comparison.id);
    final logged = earlier.where((d) => d.hasData).length;
    return Semantics(
      label:
          '$label. Target ${_formatNumber(target)}. '
          '${logged == 0 ? 'No data for the earlier days' : '$logged earlier ${logged == 1 ? 'day' : 'days'} logged'}. '
          'Today ${today.hasData ? '${_formatNumber(todayValue)} $unit' : 'no data'}',
      excludeSemantics: true,
      child: _WeekGridRow(
        label: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  color: AppColors.darkGreen,
                  fontSize: AppResponsive.font(context, 13),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            SizedBox(height: v(4)),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                'Target ${_formatNumber(target)}',
                maxLines: 1,
                style: TextStyle(
                  color: AppColors.mutedGreen,
                  fontSize: AppResponsive.font(context, 13),
                ),
              ),
            ),
          ],
        ),
        cells: [
          for (final day in earlier)
            Center(
              child: day.hasData
                  ? _DayBar(
                      progress: target <= 0
                          ? 0
                          : day.valueForNutrient(comparison.id) / target,
                    )
                  : Container(
                      width: v(14),
                      height: v(2),
                      color: AppColors.mutedGreen,
                    ),
            ),
        ],
        today: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                today.hasData ? '${_formatNumber(todayValue)} $unit' : '—',
                maxLines: 1,
                style: TextStyle(
                  color: AppColors.darkGreen,
                  fontSize: AppResponsive.font(context, 15),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            SizedBox(height: v(8)),
            _NutrientBar(value: todayValue, target: target, height: 5),
          ],
        ),
      ),
    );
  }
}

/// Small vertical bar for an earlier day with logged food.
class _DayBar extends StatelessWidget {
  const _DayBar({required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    final height = AppResponsive.value(context, 24);
    return Container(
      width: AppResponsive.value(context, 6),
      height: height,
      alignment: Alignment.bottomCenter,
      decoration: BoxDecoration(
        color: AppColors.trackGreen,
        borderRadius: BorderRadius.circular(height),
      ),
      child: FractionallySizedBox(
        heightFactor: progress.clamp(0.12, 1.0),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.darkGreen,
            borderRadius: BorderRadius.circular(height),
          ),
        ),
      ),
    );
  }
}

/// "Explore nutrition insights ↗" link row.
class InsightsLinkRow extends StatelessWidget {
  const InsightsLinkRow({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return Semantics(
      button: true,
      label: 'Explore nutrition insights',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(v(20)),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: v(52)),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: v(4)),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Explore nutrition insights',
                    style: TextStyle(
                      color: AppColors.darkGreen,
                      fontSize: AppResponsive.font(context, 16),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Icon(
                  Icons.arrow_outward_rounded,
                  color: AppColors.darkGreen,
                  size: v(24),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Insights sections, matching the Figma "Insights" frame (206:6202) at the
// 390 reference width. See docs/figma/progress/insights/design-notes.md.

/// Soft green period pill in the Insights header: calendar icon, the
/// selected period and a chevron. Opens the period picker.
class InsightsPeriodPill extends StatelessWidget {
  const InsightsPeriodPill({
    super.key,
    required this.label,
    required this.onTap,
  });

  /// "Oct 8–14 · Last 7 days".
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return Semantics(
      button: true,
      label: 'Period, $label',
      hint: 'Double tap to change',
      excludeSemantics: true,
      child: Material(
        color: AppColors.softGreen,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: v(47)),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: v(18), vertical: v(8)),
              child: Row(
                children: [
                  Icon(
                    Icons.calendar_month_outlined,
                    color: AppColors.darkGreen,
                    size: v(22),
                  ),
                  SizedBox(width: v(10)),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.darkGreen,
                        fontSize: AppResponsive.font(context, 15),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  SizedBox(width: v(10)),
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: AppColors.darkGreen,
                    size: v(24),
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

/// Yellow "A next-meal idea" card: headline, body and an optional action.
class NextMealIdeaCard extends StatelessWidget {
  const NextMealIdeaCard({
    super.key,
    required this.contextLabel,
    required this.suggestion,
    this.onAction,
  });

  /// "Today only" or "Based on your average".
  final String contextLabel;
  final InsightSuggestion suggestion;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(v(18), v(18), v(18), v(18)),
      decoration: BoxDecoration(
        color: AppColors.yellow,
        borderRadius: BorderRadius.circular(v(30)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.lightbulb_outline_rounded,
                color: AppColors.darkGreen,
                size: v(20),
              ),
              SizedBox(width: v(8)),
              Expanded(
                child: Text(
                  'A next-meal idea · $contextLabel',
                  style: TextStyle(
                    color: AppColors.darkGreen,
                    fontSize: AppResponsive.font(context, 14),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: v(10)),
          Semantics(
            header: true,
            child: Text(
              suggestion.headline,
              style: TextStyle(
                color: AppColors.darkGreen,
                fontSize: AppResponsive.font(context, 22),
                fontWeight: FontWeight.w800,
                height: 1.2,
              ),
            ),
          ),
          SizedBox(height: v(10)),
          Text(
            suggestion.description,
            style: TextStyle(
              color: AppColors.darkGreen,
              fontSize: AppResponsive.font(context, 15),
              height: 1.45,
            ),
          ),
          if (onAction != null && suggestion.actionLabel.isNotEmpty) ...[
            SizedBox(height: v(6)),
            TextButton.icon(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.darkGreen,
                minimumSize: Size(0, v(44)),
                padding: EdgeInsets.zero,
              ),
              iconAlignment: IconAlignment.end,
              icon: Icon(Icons.arrow_outward_rounded, size: v(18)),
              label: Text(
                suggestion.actionLabel,
                style: TextStyle(
                  fontSize: AppResponsive.font(context, 14),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Soft green patterns card: title, period · coverage and description.
class InsightsPatternCard extends StatelessWidget {
  const InsightsPatternCard({
    super.key,
    required this.title,
    required this.coverage,
    required this.description,
  });

  final String title;

  /// "Oct 8–14 · 1 of 7 days logged".
  final String coverage;
  final String description;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(v(18), v(20), v(18), v(20)),
      decoration: BoxDecoration(
        color: AppColors.softGreen,
        borderRadius: BorderRadius.circular(v(30)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.insights_rounded,
                color: AppColors.darkGreen,
                size: v(24),
              ),
              SizedBox(width: v(10)),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(title, style: _cardTitleStyle(context)),
                ),
              ),
            ],
          ),
          SizedBox(height: v(12)),
          Text(
            coverage,
            style: TextStyle(
              color: AppColors.darkGreen,
              fontSize: AppResponsive.font(context, 15),
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: v(10)),
          Text(
            description,
            style: TextStyle(
              color: AppColors.mutedGreen,
              fontSize: AppResponsive.font(context, 15),
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

/// "A note on these numbers" with its explanation.
class InsightsNoteSection extends StatelessWidget {
  const InsightsNoteSection({super.key, required this.body});

  final String body;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: v(6)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              'A note on these numbers',
              style: TextStyle(
                color: AppColors.darkGreen,
                fontSize: AppResponsive.font(context, 16),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          SizedBox(height: v(8)),
          Text(
            body,
            style: TextStyle(
              color: AppColors.mutedGreen,
              fontSize: AppResponsive.font(context, 14),
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

/// "Tips from your data": up to three personal tips, each stating the numbers
/// it is based on, with the matching recipe, route, or an AI question.
class NutritionTipsSection extends StatelessWidget {
  const NutritionTipsSection({
    super.key,
    required this.tips,
    required this.onOpenRecipe,
    required this.onOpenRoute,
    required this.onAskAi,
  });

  final List<NutritionTip> tips;
  final ValueChanged<String> onOpenRecipe;
  final ValueChanged<String> onOpenRoute;
  final ValueChanged<String> onAskAi;

  @override
  Widget build(BuildContext context) {
    if (tips.isEmpty) return const SizedBox.shrink();
    double v(double base) => AppResponsive.value(context, base);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            'Tips from your data',
            style: TextStyle(
              color: AppColors.darkGreen,
              fontSize: AppResponsive.font(context, 18),
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        SizedBox(height: v(4)),
        Text(
          'Based on your logged meals, targets and the recipe catalog. Not '
          'medical advice.',
          style: TextStyle(
            color: AppColors.mutedGreen,
            fontSize: AppResponsive.font(context, 12.5),
            height: 1.35,
          ),
        ),
        SizedBox(height: v(12)),
        for (final tip in tips) ...[
          _NutritionTipCard(
            tip: tip,
            onOpenRecipe: onOpenRecipe,
            onOpenRoute: onOpenRoute,
            onAskAi: onAskAi,
          ),
          SizedBox(height: v(12)),
        ],
      ],
    );
  }
}

class _NutritionTipCard extends StatelessWidget {
  const _NutritionTipCard({
    required this.tip,
    required this.onOpenRecipe,
    required this.onOpenRoute,
    required this.onAskAi,
  });

  final NutritionTip tip;
  final ValueChanged<String> onOpenRecipe;
  final ValueChanged<String> onOpenRoute;
  final ValueChanged<String> onAskAi;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    final style = TextButton.styleFrom(
      foregroundColor: AppColors.darkGreen,
      minimumSize: Size(0, v(44)),
      padding: EdgeInsets.symmetric(horizontal: v(8)),
    );
    final labelStyle = TextStyle(
      fontSize: AppResponsive.font(context, 13.5),
      fontWeight: FontWeight.w700,
    );
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(v(16), v(14), v(16), v(6)),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(v(24)),
        border: Border.all(color: AppColors.borderGreen),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tip.category.toUpperCase(),
            style: TextStyle(
              color: AppColors.mutedGreen,
              fontSize: AppResponsive.font(context, 11),
              fontWeight: FontWeight.w800,
              letterSpacing: .6,
            ),
          ),
          SizedBox(height: v(4)),
          Semantics(
            header: true,
            child: Text(
              tip.headline,
              style: TextStyle(
                color: AppColors.darkGreen,
                fontSize: AppResponsive.font(context, 17),
                fontWeight: FontWeight.w800,
                height: 1.2,
              ),
            ),
          ),
          SizedBox(height: v(6)),
          Text(
            tip.body,
            style: TextStyle(
              color: AppColors.darkGreen,
              fontSize: AppResponsive.font(context, 14),
              height: 1.4,
            ),
          ),
          SizedBox(height: v(4)),
          Wrap(
            children: [
              if (tip.recipeId != null)
                TextButton(
                  style: style,
                  onPressed: () => onOpenRecipe(tip.recipeId!),
                  child: Text('View ${tip.recipeTitle}', style: labelStyle),
                ),
              if (tip.routeName != null && tip.routeLabel != null)
                TextButton(
                  style: style,
                  onPressed: () => onOpenRoute(tip.routeName!),
                  child: Text(tip.routeLabel!, style: labelStyle),
                ),
              if (tip.askAiPrompt != null)
                TextButton(
                  style: style,
                  onPressed: () => onAskAi(tip.askAiPrompt!),
                  child: Text('Ask AI about this', style: labelStyle),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The profile photo, when the profile bloc is in the tree (not in some
/// isolated widget tests).
Uint8List? _maybePhoto(BuildContext context) {
  try {
    return context.select((ProfileIdentityBloc b) => b.state.photo);
  } catch (_) {
    return null;
  }
}
