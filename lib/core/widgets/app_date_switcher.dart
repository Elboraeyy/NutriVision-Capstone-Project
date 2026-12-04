import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme/app_colors.dart';
import '../theme/app_responsive.dart';

/// Previous / next day switcher with the selected date in the middle. When
/// [onDateTap] is set the date itself is a button (for example to open a
/// calendar) and shows a small calendar icon.
class AppDateSwitcher extends StatelessWidget {
  const AppDateSwitcher({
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
        _DayButton(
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
        _DayButton(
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

class _DayButton extends StatelessWidget {
  const _DayButton({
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
