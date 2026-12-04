import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_progress_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../domain/entities/water_intake.dart';

/// Floating "Today's water" summary card placed over the header backdrop.
class WaterProgressCard extends StatelessWidget {
  const WaterProgressCard({super.key, required this.water});

  /// Card height at the 390 reference width.
  static const double height = 226;

  static const int _segmentCount = 8;

  final WaterIntake water;

  @override
  Widget build(BuildContext context) {
    final numberFormat = NumberFormat('#,###');
    final formattedConsumed = numberFormat.format(water.consumedMl);
    final formattedGoal = numberFormat.format(water.goalMl);
    final formattedRemaining = numberFormat.format(water.remainingMl);

    final percentageDisplay = water.percentage >= 100
        ? '100%'
        : '${water.percentage.toStringAsFixed(1)}%';

    final filledSegments = (water.progress * _segmentCount).round();
    // The same colours as calories (owner request, 2026-12-03).
    final barColor = AppProgressColors.of(water.consumedMl, water.goalMl);
    final numberColor = AppProgressColors.textOf(
      water.consumedMl,
      water.goalMl,
    );

    // Fixed-height floating card: text scales up to 1.15 and the gaps between
    // rows shrink instead of overflowing.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: Semantics(
        container: true,
        label:
            'Today\'s water: $formattedConsumed of $formattedGoal ml, '
            '$percentageDisplay of goal, $formattedRemaining ml remaining',
        excludeSemantics: true,
        child: Container(
          padding: EdgeInsets.all(AppResponsive.value(context, 16)),
          decoration: BoxDecoration(
            color: AppColors.softGreen,
            borderRadius: BorderRadius.circular(
              AppResponsive.value(context, 30),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _WaterHeading(percentageLabel: '$percentageDisplay of goal'),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      formattedConsumed,
                      style: TextStyle(
                        color: numberColor,
                        fontSize: AppResponsive.font(context, 44),
                        fontWeight: FontWeight.w800,
                        height: 1.1,
                      ),
                    ),
                    Text(
                      ' ml',
                      style: TextStyle(
                        color: numberColor,
                        fontSize: AppResponsive.font(context, 16),
                        fontWeight: FontWeight.w500,
                        height: 1.1,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                'Consumed water · Shared with Home and Progress',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.mutedGreen,
                  fontSize: AppResponsive.font(context, 12),
                  height: 1.45,
                ),
              ),
              Row(
                children: [
                  for (var index = 0; index < _segmentCount; index++) ...[
                    if (index > 0)
                      SizedBox(width: AppResponsive.value(context, 4)),
                    Expanded(
                      child: Container(
                        height: AppResponsive.value(context, 8),
                        decoration: BoxDecoration(
                          color: index < filledSegments
                              ? barColor
                              : AppColors.trackGreen,
                          borderRadius: BorderRadius.circular(100),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              Row(
                children: [
                  Text(
                    '0 ml',
                    style: TextStyle(
                      color: AppColors.mutedGreen,
                      fontSize: AppResponsive.font(context, 11),
                      height: 1.45,
                    ),
                  ),
                  SizedBox(width: AppResponsive.value(context, 8)),
                  Expanded(
                    child: Text(
                      'Daily goal $formattedGoal ml',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: AppColors.darkGreen,
                        fontSize: AppResponsive.font(context, 11),
                        fontWeight: FontWeight.w700,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
              Text(
                '$formattedRemaining ml remaining',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.darkGreen,
                  fontSize: AppResponsive.font(context, 13),
                  fontWeight: FontWeight.w700,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WaterHeading extends StatelessWidget {
  const _WaterHeading({required this.percentageLabel});

  final String percentageLabel;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          Icons.water_drop_outlined,
          color: AppColors.darkGreen,
          size: AppResponsive.value(context, 19),
        ),
        SizedBox(width: AppResponsive.value(context, 7)),
        Expanded(
          child: Text(
            "Today's water",
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: AppColors.darkGreen,
              fontSize: AppResponsive.font(context, 16),
              fontWeight: FontWeight.w800,
              height: 1.45,
            ),
          ),
        ),
        SizedBox(width: AppResponsive.value(context, 8)),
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
            percentageLabel,
            style: TextStyle(
              color: AppColors.darkGreen,
              fontSize: AppResponsive.font(context, 11),
              fontWeight: FontWeight.w700,
              height: 1.45,
            ),
          ),
        ),
      ],
    );
  }
}
