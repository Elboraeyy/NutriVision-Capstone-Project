import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_responsive.dart';

/// Shared green header used across the app screens.
///
/// The visual structure stays consistent while each screen can provide its
/// own title, subtitle, eyebrow, corner radius, and optional back action.
/// [alignment] places the text block inside the header body; a start
/// (negative x) alignment also left-aligns the text, as on the auth screens.
/// With [onBack], the text block starts below the back row so the two never
/// overlap. [maxTextScale] caps the header's text scaling, because the header
/// has a fixed height.
class AppGreenHeader extends StatelessWidget {
  const AppGreenHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.eyebrow,
    this.onBack,
    this.backLabel = 'Back',
    this.height = AppResponsive.standardHeaderHeight,
    this.cornerRadius = 52,
    this.alignment = Alignment.center,
    this.horizontalPadding = 22,
    this.titleSize = 29,
    this.subtitleSize = 12,
    this.eyebrowGap = 8,
    this.subtitleGap = 9,
    this.maxTextScale,
    this.eyebrowTrailing,
  });

  final String title;
  final String subtitle;
  final String? eyebrow;
  final VoidCallback? onBack;
  final String backLabel;
  final double height;
  final double cornerRadius;
  final Alignment alignment;
  final double horizontalPadding;
  final double titleSize;
  final double subtitleSize;
  final double eyebrowGap;
  final double subtitleGap;
  final double? maxTextScale;

  /// Optional widget filling the rest of the eyebrow row, such as the
  /// onboarding progress bar.
  final Widget? eyebrowTrailing;

  /// Height kept free for the back row below the status bar.
  static const double backRowHeight = 40;

  @override
  Widget build(BuildContext context) {
    final scale = AppResponsive.scale(context);
    final topInset = MediaQuery.paddingOf(context).top;
    final alignStart = alignment.x < 0;
    final textAlign = alignStart ? TextAlign.start : TextAlign.center;

    final backInset = onBack == null
        ? 0.0
        : AppResponsive.value(context, backRowHeight);

    final header = Container(
      height: AppResponsive.value(context, height) + topInset,
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.green,
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(
            AppResponsive.value(context, cornerRadius),
          ),
          bottomRight: Radius.circular(
            AppResponsive.value(context, cornerRadius),
          ),
        ),
      ),
      child: Stack(
        children: [
          if (onBack != null)
            Positioned(
              top: topInset + AppResponsive.value(context, 5),
              left: AppResponsive.value(context, 12),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: onBack,
                  borderRadius: BorderRadius.circular(24),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: AppResponsive.value(context, 8),
                      vertical: AppResponsive.value(context, 7),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.arrow_back_rounded,
                          color: Colors.white,
                          size: 22 * scale,
                        ),
                        SizedBox(width: AppResponsive.value(context, 6)),
                        Text(
                          backLabel,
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
            ),
          Positioned.fill(
            top: topInset + backInset,
            left: 0,
            right: 0,
            // At very large text the block scales down to the fixed header
            // height instead of overflowing; otherwise it renders at 1:1.
            child: LayoutBuilder(
              builder: (context, constraints) => Align(
                alignment: alignment,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: alignment,
                  child: SizedBox(
                    width: constraints.maxWidth,
                    child: _textBlock(context, alignStart, textAlign),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
    final maxScale = maxTextScale;
    return maxScale == null
        ? header
        : MediaQuery.withClampedTextScaling(
            maxScaleFactor: maxScale,
            child: header,
          );
  }

  Widget _textBlock(
    BuildContext context,
    bool alignStart,
    TextAlign textAlign,
  ) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: AppResponsive.value(context, horizontalPadding),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: alignStart
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.center,
        children: [
          if (eyebrow != null) ...[
            _eyebrowRow(context, textAlign),
            SizedBox(height: AppResponsive.value(context, eyebrowGap)),
          ],
          Text(
            title,
            textAlign: textAlign,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white,
              fontSize: AppResponsive.font(context, titleSize),
              fontWeight: FontWeight.w800,
              height: 1.08,
            ),
          ),
          SizedBox(height: AppResponsive.value(context, subtitleGap)),
          Text(
            subtitle,
            textAlign: textAlign,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: AppColors.softGreen,
              fontSize: AppResponsive.font(context, subtitleSize),
              height: 1.25,
            ),
          ),
        ],
      ),
    );
  }

  Widget _eyebrowRow(BuildContext context, TextAlign textAlign) {
    final label = Text(
      eyebrow!,
      textAlign: textAlign,
      style: TextStyle(
        color: AppColors.lime,
        fontSize: AppResponsive.font(context, 11),
        fontWeight: FontWeight.w700,
        letterSpacing: .25,
      ),
    );
    final trailing = eyebrowTrailing;
    if (trailing == null) return label;
    return Row(
      children: [
        label,
        SizedBox(width: AppResponsive.value(context, 11)),
        Expanded(child: trailing),
      ],
    );
  }
}
