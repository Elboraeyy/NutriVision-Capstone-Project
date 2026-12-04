import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_progress_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../../../core/widgets/app_pinned_summary_header.dart';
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
            child: AppPinnedSummaryHeader(
              title: widget.title,
              visible: show,
              summary: _CompactSummary(
                comparisons: widget.comparisons,
                onTap: _toTop,
              ),
            ),
          ),
          widget.navigation,
        ],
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
      child: InkWell(
        onTap: onTap,
        child: Padding(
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
    );
  }
}
