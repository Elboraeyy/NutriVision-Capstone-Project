import 'package:flutter/material.dart';

/// Shared NutriVision motion (owner request, 2026-12-04: a premium feel
/// across the app). Every effect is short, eases out, and is skipped when the
/// system asks for reduced motion.
abstract final class AppMotion {
  static const Duration fast = Duration(milliseconds: 140);
  static const Duration medium = Duration(milliseconds: 420);
  static const Duration slow = Duration(milliseconds: 700);
  static const Curve curve = Curves.easeOutCubic;

  /// Delay between items that enter one after another.
  static const Duration stagger = Duration(milliseconds: 60);

  /// At most this many items wait for the ones before them.
  static const int maxStaggered = 8;

  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;
}

/// Fades [child] in while it rises a little, once, when it first appears.
/// [index] staggers items in a list: each starts [AppMotion.stagger] after
/// the one before.
class AppEntrance extends StatefulWidget {
  const AppEntrance({super.key, this.index = 0, required this.child});

  final int index;
  final Widget child;

  /// Wraps each of [children] in an [AppEntrance], staggered in order.
  static List<Widget> list(List<Widget> children, {int startIndex = 0}) => [
    for (var i = 0; i < children.length; i++)
      AppEntrance(index: startIndex + i, child: children[i]),
  ];

  @override
  State<AppEntrance> createState() => _AppEntranceState();
}

class _AppEntranceState extends State<AppEntrance>
    with SingleTickerProviderStateMixin {
  // The stagger is a quiet start inside one animation, so no timer waits.
  late final int _steps = widget.index.clamp(0, AppMotion.maxStaggered);
  late final Duration _delay = AppMotion.stagger * _steps;
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppMotion.medium + _delay,
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _controller,
    curve: Interval(
      _delay.inMicroseconds / (AppMotion.medium + _delay).inMicroseconds,
      1,
      curve: AppMotion.curve,
    ),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (AppMotion.reduced(context)) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _curve,
      child: widget.child,
      builder: (context, child) {
        final t = _curve.value;
        if (t == 1) return child!;
        // Screen readers get the content at once, not after the fade.
        return Opacity(
          opacity: t,
          alwaysIncludeSemantics: true,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * 18),
            child: child,
          ),
        );
      },
    );
  }
}

/// Shrinks [child] slightly while a finger is on it, then springs back, so
/// taps feel physical. It only listens: taps and drags still reach [child].
class AppPressable extends StatefulWidget {
  const AppPressable({
    super.key,
    required this.child,
    this.enabled = true,
    this.scale = .97,
  });

  final Widget child;
  final bool enabled;
  final double scale;

  @override
  State<AppPressable> createState() => _AppPressableState();
}

class _AppPressableState extends State<AppPressable> {
  bool _down = false;

  void _set(bool down) {
    if (_down != down && mounted) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled || AppMotion.reduced(context)) return widget.child;
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: AppMotion.fast,
        curve: _down ? Curves.easeOut : Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}

/// Animates a 0–1 progress [value] (rings and bars): it fills from zero
/// when first shown and moves smoothly when the value changes.
class AppAnimatedProgress extends StatelessWidget {
  const AppAnimatedProgress({
    super.key,
    required this.value,
    required this.builder,
  });

  final double value;
  final Widget Function(BuildContext context, double value) builder;

  @override
  Widget build(BuildContext context) {
    final target = value.isFinite ? value : 0.0;
    if (AppMotion.reduced(context)) return builder(context, target);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: target),
      duration: AppMotion.slow,
      curve: AppMotion.curve,
      builder: (context, animated, _) => builder(context, animated),
    );
  }
}

/// Shows a whole number that counts smoothly to its new [value] when it
/// changes; [builder] shows it. It appears at its value the first time, and
/// jumps when the old value was 0 (data that was still loading).
class AppAnimatedCount extends StatefulWidget {
  const AppAnimatedCount({
    super.key,
    required this.value,
    required this.builder,
  });

  final int value;
  final Widget Function(BuildContext context, int value) builder;

  @override
  State<AppAnimatedCount> createState() => _AppAnimatedCountState();
}

class _AppAnimatedCountState extends State<AppAnimatedCount>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppMotion.slow,
    value: 1,
  );
  late double _from = widget.value.toDouble();

  int get _shown =>
      (_from +
              (widget.value - _from) *
                  AppMotion.curve.transform(_controller.value))
          .round();

  @override
  void didUpdateWidget(AppAnimatedCount oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value == widget.value) return;
    if (oldWidget.value == 0 || AppMotion.reduced(context)) {
      _from = widget.value.toDouble();
      _controller.value = 1;
      return;
    }
    _from =
        (_from +
                (oldWidget.value - _from) *
                    AppMotion.curve.transform(_controller.value))
            .toDouble();
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => widget.builder(context, _shown),
    );
  }
}
