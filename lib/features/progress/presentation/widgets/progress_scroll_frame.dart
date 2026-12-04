import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_progress_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../domain/entities/nutrient_comparison.dart';

/// Progress and Nutrition insights frame (owner request, 2026-12-03): the
/// page scrolls with its full header and nutrition card; once the card has
/// scrolled away, a green header with [title] stays fixed at the top with a
/// compact summary of [comparisons] under it. Tapping the summary returns to
/// the top.
class ProgressScrollFrame extends StatefulWidget {
  const ProgressScrollFrame({
    super.key,
    required this.title,
    required this.comparisons,
    required this.body,
    required this.navigation,
  });

  final String title;

  /// Empty while loading: nothing is pinned then.
  final List<NutrientComparison> comparisons;

  /// The scrollable page, built on the frame's controller.
  final Widget Function(ScrollController controller) body;
  final Widget navigation;

  /// Scroll offsets (390 reference) that pin and unpin the summary; the gap
  /// keeps it from flickering at the edge.
  static const double pinAfter = 220;
  static const double unpinBefore = 160;

  @override
  State<ProgressScrollFrame> createState() => _ProgressScrollFrameState();
}

class _ProgressScrollFrameState extends State<ProgressScrollFrame> {
  final _scroll = ScrollController();
  bool _pinned = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    final offset = _scroll.offset;
    final pinned = _pinned
        ? offset > AppResponsive.value(context, ProgressScrollFrame.unpinBefore)
        : offset > AppResponsive.value(context, ProgressScrollFrame.pinAfter);
    if (pinned != _pinned) setState(() => _pinned = pinned);
  }

  void _toTop() {
    if (!_scroll.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _scroll.jumpTo(0);
    } else {
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 240);
    final show = _pinned && widget.comparisons.isNotEmpty;
    // The page's controller is the primary one, so tapping the current tab
    // still returns to the top.
    return PrimaryScrollController(
      controller: _scroll,
      child: AppOverlayScaffold(
        // A strip behind the status bar is always green.
        header: Container(
          height: MediaQuery.paddingOf(context).top,
          color: AppColors.green,
        ),
        body: widget.body(_scroll),
        foregrounds: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: AnimatedSwitcher(
              duration: duration,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SizeTransition(
                  sizeFactor: animation,
                  axisAlignment: -1,
                  child: child,
                ),
              ),
              child: show
                  ? _PinnedHeader(
                      key: const ValueKey('pinned'),
                      title: widget.title,
                      comparisons: widget.comparisons,
                      onTap: _toTop,
                    )
                  : const SizedBox.shrink(key: ValueKey('hidden')),
            ),
          ),
          widget.navigation,
        ],
      ),
    );
  }
}

/// The fixed green header with [title] and the compact summary card.
class _PinnedHeader extends StatelessWidget {
  const _PinnedHeader({
    super.key,
    required this.title,
    required this.comparisons,
    required this.onTap,
  });

  final String title;
  final List<NutrientComparison> comparisons;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    final top = MediaQuery.paddingOf(context).top;
    final radius = Radius.circular(v(32));
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: SizedBox(
        height: top + v(124),
        child: Stack(
          children: [
            // Cream behind the header and card, so the page scrolling under
            // them is hidden and only the compact card shows (owner report,
            // 2026-12-04).
            Container(
              key: const ValueKey('pinned-backdrop'),
              height: top + v(124),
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
              height: v(66),
              child: _CompactSummary(comparisons: comparisons, onTap: onTap),
            ),
          ],
        ),
      ),
    );
  }
}

/// One line: calories against the target, then the macros with small bars.
class _CompactSummary extends StatelessWidget {
  const _CompactSummary({required this.comparisons, required this.onTap});

  final List<NutrientComparison> comparisons;
  final VoidCallback onTap;

  static final _number = NumberFormat.decimalPattern();

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    NutrientComparison? byId(String id) {
      for (final c in comparisons) {
        if (c.id == id) return c;
      }
      return null;
    }

    final calories = byId('calories');
    final macros = [
      for (final id in const ['protein', 'carbs', 'fat']) ?byId(id),
    ];
    final label =
        'Pinned summary: '
        '${comparisons.map((c) => '${c.label} ${_number.format(c.consumed)} of ${_number.format(c.target)} ${c.unit}').join(', ')}. '
        'Double tap to go back to the top.';
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: AppColors.surfaceGreen,
        borderRadius: BorderRadius.circular(v(24)),
        elevation: 0,
        shadowColor: Colors.transparent,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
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
            padding: EdgeInsets.symmetric(horizontal: v(14), vertical: v(8)),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: MediaQuery.sizeOf(context).width - v(2 * (20 + 14)),
                child: Row(
                  children: [
                    if (calories != null)
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${_number.format(calories.consumed)} kcal',
                              maxLines: 1,
                              style: TextStyle(
                                color: AppProgressColors.textOf(
                                  calories.consumed,
                                  calories.target,
                                ),
                                fontSize: AppResponsive.font(context, 17),
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              'of ${_number.format(calories.target)} kcal',
                              maxLines: 1,
                              style: TextStyle(
                                color: AppColors.mutedGreen,
                                fontSize: AppResponsive.font(context, 11),
                              ),
                            ),
                          ],
                        ),
                      ),
                    for (final macro in macros) ...[
                      SizedBox(width: v(8)),
                      SizedBox(
                        width: v(52),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${macro.label[0]} ${macro.consumed}${macro.unit}',
                              maxLines: 1,
                              style: TextStyle(
                                color: AppColors.darkGreen,
                                fontSize: AppResponsive.font(context, 11),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            SizedBox(height: v(4)),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(v(4)),
                              child: LinearProgressIndicator(
                                value: macro.progress,
                                minHeight: 3,
                                backgroundColor: AppColors.green.withValues(
                                  alpha: .13,
                                ),
                                color: AppProgressColors.of(
                                  macro.consumed,
                                  macro.target,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
