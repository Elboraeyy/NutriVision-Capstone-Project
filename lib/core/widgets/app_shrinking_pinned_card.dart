import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_responsive.dart';
import '../theme/app_shadows.dart';

/// The nutrition card pinned at the top of Home and Progress (owner request,
/// 2026-12-04). The green header stays still; the page's full card scrolls
/// up over it, and once it reaches the top of the screen it shrinks, with an
/// animation, into the [compact] card that stays there. Scrolling back grows
/// it to [fullHeight] again and hands over to the page's own card.
///
/// Place it at the top of the screen's overlay stack (top, left and right 0)
/// and hide the page's own card while [pinned] is true.
class AppShrinkingPinnedCard extends StatefulWidget {
  const AppShrinkingPinnedCard({
    super.key,
    required this.pinned,
    required this.fullHeight,
    required this.compactHeight,
    required this.full,
    required this.compact,
  });

  /// Gap between the status bar and the pinned card (390 reference).
  static const double topGap = 8;

  /// Where the card's top sits while pinned, in screen coordinates.
  static double pinnedTop(BuildContext context) =>
      MediaQuery.paddingOf(context).top + AppResponsive.value(context, topGap);

  final bool pinned;

  /// Height of the page's full card, in logical pixels.
  final double fullHeight;

  /// Height of the compact card at the 390 reference width.
  final double compactHeight;

  /// The full card's content, shown while the card shrinks or grows.
  final Widget full;

  /// The compact card's content; the frame gives it its rounded surface.
  final Widget compact;

  @override
  State<AppShrinkingPinnedCard> createState() => _AppShrinkingPinnedCardState();
}

class _AppShrinkingPinnedCardState extends State<AppShrinkingPinnedCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
    value: widget.pinned ? 1 : 0,
  );

  @override
  void didUpdateWidget(AppShrinkingPinnedCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.pinned == oldWidget.pinned) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = widget.pinned ? 1 : 0;
    } else if (widget.pinned) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    final cardTop = AppShrinkingPinnedCard.pinnedTop(context);
    final compactHeight = v(widget.compactHeight);
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final raw = _controller.value;
        if (raw == 0) return const SizedBox.shrink();
        final t = Curves.easeInOutCubic.transform(raw);
        final height = lerpDouble(widget.fullHeight, compactHeight, t)!;
        final radius = BorderRadius.circular(lerpDouble(v(30), v(24), t)!);
        final settled = raw == 1;
        final bandHeight = cardTop + compactHeight + v(20);
        return SizedBox(
          height: cardTop + height,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Green behind the pinned card, fading out below it, so the
              // page passing over the header is hidden around the card.
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: bandHeight,
                child: IgnorePointer(
                  child: Opacity(
                    opacity: t,
                    child: DecoratedBox(
                      key: const ValueKey('pinned-band'),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: [
                            0,
                            (cardTop + compactHeight / 2) / bandHeight,
                            1,
                          ],
                          colors: [
                            AppColors.green,
                            AppColors.green,
                            AppColors.green.withValues(alpha: 0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: cardTop,
                left: v(20),
                right: v(20),
                height: height,
                child: IgnorePointer(
                  ignoring: !settled,
                  child: Container(
                    key: const ValueKey('pinned-card'),
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceGreen,
                      borderRadius: radius,
                      boxShadow: AppShadows.floating,
                    ),
                    child: Material(
                      type: MaterialType.transparency,
                      child: Stack(
                        children: [
                          if (t < .6)
                            ExcludeSemantics(
                              child: Opacity(
                                opacity: (1 - t / .6).clamp(0.0, 1.0),
                                child: OverflowBox(
                                  alignment: Alignment.topCenter,
                                  minHeight: widget.fullHeight,
                                  maxHeight: widget.fullHeight,
                                  child: widget.full,
                                ),
                              ),
                            ),
                          if (t > .4)
                            Opacity(
                              opacity: ((t - .4) / .6).clamp(0.0, 1.0),
                              child: OverflowBox(
                                alignment: Alignment.topCenter,
                                minHeight: compactHeight,
                                maxHeight: compactHeight,
                                child: widget.compact,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
