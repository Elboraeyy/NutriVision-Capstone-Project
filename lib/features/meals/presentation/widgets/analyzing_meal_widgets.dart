import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';

/// Pale status card shown while a meal photo is analyzed
/// (Figma "Analysis status").
class AnalyzingStatusCard extends StatelessWidget {
  const AnalyzingStatusCard({super.key});

  @override
  Widget build(BuildContext context) {
    final spinner = AppResponsive.value(context, 32);
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(AppResponsive.value(context, 20)),
        decoration: BoxDecoration(
          color: AppColors.surfaceGreen,
          borderRadius: BorderRadius.circular(AppResponsive.value(context, 30)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                SizedBox(
                  width: spinner,
                  height: spinner,
                  child: CircularProgressIndicator(
                    strokeWidth: AppResponsive.value(context, 3),
                    color: AppColors.green,
                    backgroundColor: AppColors.trackGreen,
                  ),
                ),
                SizedBox(width: AppResponsive.value(context, 12)),
                Expanded(
                  child: Text(
                    'Analyzing your photo…',
                    style: TextStyle(
                      color: AppColors.darkGreen,
                      fontSize: AppResponsive.font(context, 18),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: AppResponsive.value(context, 16)),
            Text(
              'Identifying foods and estimating portions. '
              'You can adjust the details next.',
              style: TextStyle(
                color: AppColors.mutedGreen,
                fontSize: AppResponsive.font(context, 14),
                height: 1.55,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Full-width pill button used for the analysis actions.
class AnalyzingActionButton extends StatelessWidget {
  const AnalyzingActionButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.primary = false,
  });

  final String label;

  /// Null disables the button (for example while the analysis runs).
  final VoidCallback? onPressed;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final shape = StadiumBorder(
      side: primary
          ? BorderSide.none
          : const BorderSide(color: AppColors.borderGreen),
    );
    return Material(
      color: primary
          ? AppColors.green.withValues(alpha: onPressed == null ? .5 : 1)
          : AppColors.cream,
      shape: shape,
      child: InkWell(
        onTap: onPressed,
        customBorder: shape,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: AppResponsive.value(context, 52),
          ),
          child: Center(
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: AppResponsive.value(context, 20),
                vertical: AppResponsive.value(context, 8),
              ),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: primary ? Colors.white : AppColors.green,
                  fontSize: AppResponsive.font(context, 14),
                  fontWeight: primary ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
