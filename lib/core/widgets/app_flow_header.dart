import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_responsive.dart';

/// Green, left-aligned flow header shared by the meals, meal plan, profile,
/// and AI assistant screens, matching the Figma "Flow header" (back action,
/// large title, short subtitle).
class AppFlowHeader extends StatelessWidget {
  const AppFlowHeader({
    super.key,
    required this.title,
    required this.subtitle,
    required this.onBack,
    this.backLabel = 'Back',
    this.bodyHeight = height,
    this.titleMaxLines = 1,
    this.trailingLabel,
  });

  /// Default header height below the status bar at the 390 reference width.
  static const double height = 137;

  final String title;
  final String subtitle;
  final VoidCallback onBack;
  final String backLabel;

  /// Height below the status bar at the 390 reference width. Frames such as
  /// View In Diary use a slightly taller flow header than [height].
  final double bodyHeight;

  /// Lines the title may wrap to. Above 1 the title wraps at the Figma text
  /// width (300 at the 390 reference), e.g. AI Plan Generate.
  final int titleMaxLines;

  /// Optional static label at the right of the back row, e.g. "NutriVision
  /// AI" on AI Conversation.
  final String? trailingLabel;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final radius = Radius.circular(AppResponsive.value(context, 48));

    // Fixed-height header: text scales with the system setting up to 1.15.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: Container(
        width: double.infinity,
        height: topInset + AppResponsive.value(context, bodyHeight),
        padding: EdgeInsets.fromLTRB(
          AppResponsive.value(context, 20),
          topInset + AppResponsive.value(context, 8),
          AppResponsive.value(context, 20),
          AppResponsive.value(context, 22),
        ),
        decoration: BoxDecoration(
          color: AppColors.green,
          borderRadius: BorderRadius.only(
            bottomLeft: radius,
            bottomRight: radius,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: AppResponsive.value(context, 40),
              child: Row(
                children: [
                  if (trailingLabel == null)
                    Flexible(child: _backLink(context))
                  else ...[
                    _backLink(context),
                    SizedBox(width: AppResponsive.value(context, 12)),
                    Expanded(
                      child: Text(
                        trailingLabel!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: AppResponsive.font(context, 14),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            SizedBox(height: AppResponsive.value(context, 8)),
            // Title block fills the remaining fixed height and scales down
            // instead of overflowing on small phones or large text.
            Expanded(
              child: Align(
                alignment: Alignment.bottomLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.bottomLeft,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: titleMaxLines > 1
                              ? AppResponsive.value(context, 300)
                              : double.infinity,
                        ),
                        child: Text(
                          title,
                          maxLines: titleMaxLines,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: AppResponsive.font(context, 29),
                            fontWeight: FontWeight.w800,
                            height: 1.15,
                          ),
                        ),
                      ),
                      SizedBox(height: AppResponsive.value(context, 8)),
                      Text(
                        subtitle,
                        maxLines: 1,
                        style: TextStyle(
                          color: AppColors.softGreen,
                          fontSize: AppResponsive.font(context, 13),
                          height: 1.4,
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
    );
  }

  Widget _backLink(BuildContext context) {
    return Semantics(
      button: true,
      label: backLabel,
      excludeSemantics: true,
      child: InkWell(
        onTap: onBack,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: AppResponsive.value(context, 2),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.arrow_back_rounded,
                color: Colors.white,
                size: AppResponsive.value(context, 20),
              ),
              SizedBox(width: AppResponsive.value(context, 10)),
              Text(
                backLabel,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: AppResponsive.font(context, 13),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
