import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_progress_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../../../core/widgets/app_scroll_forwarder.dart';
import '../../../../core/widgets/app_shrinking_pinned_card.dart';
import '../../domain/entities/nutrient_comparison.dart';
import '../../../../core/widgets/app_motion.dart';

/// Progress and Nutrition insights frame (owner request, 2026-12-04, same
/// as Home): the green [header] and the page's nutrition card (wrapped with
/// the `pinnable` callback of [body]) move up with the page, and once the
/// card reaches the top of the screen it shrinks into a compact summary of
/// [comparisons] that stays there. Tapping the summary returns to the top.
class ProgressScrollFrame extends StatefulWidget {
  const ProgressScrollFrame({
    super.key,
    required this.comparisons,
    required this.header,
    required this.body,
    required this.navigation,
  });

  /// Empty while loading: nothing is pinned then.
  final List<NutrientComparison> comparisons;

  /// The green header; it scrolls up with the page.
  final Widget header;

  /// The scrollable page, built on the frame's controller. Wrap the
  /// nutrition card with `pinnable` so it can rise over the header and
  /// shrink at the top.
  final Widget Function(
    ScrollController controller,
    Widget Function(Widget card) pinnable,
  )
  body;
  final Widget navigation;

  /// Height of the compact summary at the 390 reference width.
  static const double compactHeight = 66;

  @override
  State<ProgressScrollFrame> createState() => _ProgressScrollFrameState();
}

class _ProgressScrollFrameState extends State<ProgressScrollFrame> {
  final _scroll = ScrollController();
  final _cardKey = GlobalKey();
  final _overlayKey = GlobalKey();
  bool _pinned = false;

  /// The page's card and where it sits in the page (scroll offset 0).
  Widget? _card;
  Rect? _cardRect;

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

  double get _offset =>
      _scroll.hasClients ? _scroll.offset.clamp(0.0, double.infinity) : 0.0;

  /// How far the page scrolls before the card reaches the top of the screen.
  double? get _travel {
    final rect = _cardRect;
    if (rect == null) return null;
    return rect.top - AppShrinkingPinnedCard.pinnedTop(context);
  }

  void _onScroll() {
    final travel = _travel;
    if (travel == null || widget.comparisons.isEmpty) return;
    final offset = _offset;
    final pinned = _pinned
        ? offset > travel - AppResponsive.value(context, 4)
        : offset >= travel;
    if (pinned != _pinned) setState(() => _pinned = pinned);
  }

  /// Reads where the page laid the card out, after each frame that built it.
  void _measure() {
    if (!mounted) return;
    final box = _cardKey.currentContext?.findRenderObject() as RenderBox?;
    final frame = context.findRenderObject() as RenderBox?;
    if (box == null || !box.attached || !box.hasSize || frame == null) {
      if (_cardRect != null) setState(() => _cardRect = null);
      return;
    }
    // Relative to this frame, so a route transition moving the whole
    // screen does not shift it.
    final global = box.localToGlobal(Offset.zero, ancestor: frame);
    // While the card is drawn above the header, the page holds a placeholder
    // of its size; the drawn card gives the height.
    final overlay =
        _overlayKey.currentContext?.findRenderObject() as RenderBox?;
    final height = overlay != null && overlay.attached && overlay.hasSize
        ? overlay.size.height
        : box.size.height;
    final rect = Rect.fromLTWH(
      global.dx,
      global.dy + _offset,
      box.size.width,
      height,
    );
    final old = _cardRect;
    if (old == null ||
        (old.top - rect.top).abs() > .5 ||
        (old.height - rect.height).abs() > .5 ||
        (old.left - rect.left).abs() > .5 ||
        (old.width - rect.width).abs() > .5) {
      setState(() => _cardRect = rect);
      _onScroll();
    }
  }

  Widget _pinnable(Widget card) {
    _card = card;
    final rect = _cardRect;
    // The card itself is in the page until it is measured, and while pinned
    // (then it scrolls on with the page, leaving no gap). Otherwise it is
    // drawn above the header and the page keeps its space.
    final inPage = rect == null || _pinned;
    return KeyedSubtree(
      key: _cardKey,
      child: inPage ? card : SizedBox(height: rect.height),
    );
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
    _card = null;
    final body = widget.body(_scroll, _pinnable);
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
    final card = _card;
    final rect = _card == null ? null : _cardRect;
    final hasSummary = widget.comparisons.isNotEmpty && card != null;
    // The page's controller is the primary one, so tapping the current tab
    // still returns to the top.
    return PrimaryScrollController(
      controller: _scroll,
      child: AppOverlayScaffold(
        header: AnimatedBuilder(
          animation: _scroll,
          child: widget.header,
          builder: (context, child) =>
              Transform.translate(offset: Offset(0, -_offset), child: child),
        ),
        body: body,
        foregrounds: [
          // Keyed: the list changes when the copy goes, and the shrinking
          // card must keep its state to animate.
          if (card != null && rect != null && !_pinned)
            Positioned(
              key: const ValueKey('card-over-header'),
              top: 0,
              left: rect.left,
              width: rect.width,
              child: AnimatedBuilder(
                animation: _scroll,
                child: AppScrollForwarder(
                  controller: _scroll,
                  child: KeyedSubtree(key: _overlayKey, child: card),
                ),
                builder: (context, child) => Transform.translate(
                  offset: Offset(0, rect.top - _offset),
                  child: child,
                ),
              ),
            ),
          // The status bar stays green while the header scrolls away.
          Positioned(
            key: const ValueKey('status-bar'),
            top: 0,
            left: 0,
            right: 0,
            height: MediaQuery.paddingOf(context).top,
            child: const ColoredBox(color: AppColors.green),
          ),
          if (hasSummary && rect != null)
            Positioned(
              key: const ValueKey('shrinking-card'),
              top: 0,
              left: 0,
              right: 0,
              child: AppShrinkingPinnedCard(
                pinned: _pinned,
                fullHeight: rect.height,
                compactHeight: ProgressScrollFrame.compactHeight,
                full: card,
                compact: _CompactSummary(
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
                            child: AppAnimatedProgress(
                              value: macro.progress,
                              builder: (context, animated) =>
                                  LinearProgressIndicator(
                                    value: animated,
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
