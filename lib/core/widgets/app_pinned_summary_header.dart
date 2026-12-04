import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_responsive.dart';

/// A green header with [title] and a compact [summary] card under it that
/// slides in from the top while [visible] (owner requests, 2026-12-03 and
/// 2026-12-04). Used on Home and Progress once the page's own header and
/// nutrition card have scrolled away. A cream backdrop covers the screen down
/// to below the card, so the page scrolling underneath is hidden and only the
/// card shows there.
///
/// Place it at the top of a screen's overlay stack.
class AppPinnedSummaryHeader extends StatelessWidget {
  const AppPinnedSummaryHeader({
    super.key,
    required this.title,
    required this.visible,
    required this.summary,
    this.summaryHeight = 66,
  });

  final String title;
  final bool visible;

  /// The compact card's content; the header gives it its rounded surface.
  final Widget summary;

  /// Height of the card at the 390 reference width.
  final double summaryHeight;

  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 240);
    return AnimatedSwitcher(
      duration: duration,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SizeTransition(
          sizeFactor: animation,
          axisAlignment: -1,
          child: child,
        ),
      ),
      child: visible
          ? _PinnedHeader(
              key: const ValueKey('pinned'),
              title: title,
              summary: summary,
              summaryHeight: summaryHeight,
            )
          : const SizedBox.shrink(key: ValueKey('hidden')),
    );
  }
}

class _PinnedHeader extends StatelessWidget {
  const _PinnedHeader({
    super.key,
    required this.title,
    required this.summary,
    required this.summaryHeight,
  });

  final String title;
  final Widget summary;
  final double summaryHeight;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    final top = MediaQuery.paddingOf(context).top;
    final radius = Radius.circular(v(32));
    final height = top + v(52 + summaryHeight + 6);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: SizedBox(
        height: height,
        child: Stack(
          children: [
            Container(
              key: const ValueKey('pinned-backdrop'),
              height: height,
              color: AppColors.cream,
            ),
            Container(
              height: top + v(84),
              padding: EdgeInsets.fromLTRB(v(20), top + v(14), v(20), 0),
              alignment: Alignment.topLeft,
              decoration: BoxDecoration(
                color: AppColors.green,
                borderRadius: BorderRadius.only(
                  bottomLeft: radius,
                  bottomRight: radius,
                ),
              ),
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: AppResponsive.font(context, 20),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            Positioned(
              left: v(20),
              right: v(20),
              top: top + v(52),
              height: v(summaryHeight),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(v(24)),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.darkGreen.withValues(alpha: .1),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Material(
                  color: AppColors.surfaceGreen,
                  borderRadius: BorderRadius.circular(v(24)),
                  clipBehavior: Clip.antiAlias,
                  child: summary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
