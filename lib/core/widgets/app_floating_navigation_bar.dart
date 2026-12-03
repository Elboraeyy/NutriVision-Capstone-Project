import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_responsive.dart';

/// Item definition for the floating navigation bar.
class AppFloatingNavigationItem {
  const AppFloatingNavigationItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// The canonical 5 navigation items used across NutriVision.
const List<AppFloatingNavigationItem> kAppNavigationItems = [
  AppFloatingNavigationItem(
    label: 'Home',
    icon: Icons.home_outlined,
    selectedIcon: Icons.home_rounded,
  ),
  AppFloatingNavigationItem(
    label: 'Meal Plan',
    icon: Icons.calendar_today_outlined,
    selectedIcon: Icons.calendar_month_rounded,
  ),
  AppFloatingNavigationItem(
    label: 'Discover',
    icon: Icons.explore_outlined,
    selectedIcon: Icons.explore_rounded,
  ),
  AppFloatingNavigationItem(
    label: 'Progress',
    icon: Icons.insights_outlined,
    selectedIcon: Icons.insights_rounded,
  ),
  AppFloatingNavigationItem(
    label: 'Profile',
    icon: Icons.person_outline_rounded,
    selectedIcon: Icons.person_rounded,
  ),
];

/// Canonical floating pill navigation bar used in NutriVision.
class AppFloatingNavigationBar extends StatefulWidget {
  const AppFloatingNavigationBar({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
    this.items = kAppNavigationItems,
    this.onReselected,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// Called when the tab already shown is tapped again. Without it, the
  /// page's scroll views (the route's primary scroll controller) return to
  /// the top (owner request, 2026-12-03).
  final VoidCallback? onReselected;
  final List<AppFloatingNavigationItem> items;

  /// Holds the last selected tab index across screen navigations so the indicator
  /// can glide smoothly from the previous position to the new screen's position.
  static int lastKnownIndex = 0;

  /// Returns the ergonomic floating bottom offset for the navigation bar,
  /// keeping it safely above device system gesture bars (e.g. iOS home indicator)
  /// while preserving a compact, floating feel.
  static double bottomOffset(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    if (bottomInset > 35) {
      // Hardware/virtual 3-button navigation bar on Android
      return bottomInset + AppResponsive.value(context, 14);
    } else if (bottomInset > 0) {
      // Gesture bar / iOS home indicator (usually ~24-34dp)
      return bottomInset + AppResponsive.value(context, 2);
    }
    // No system inset (tablets, desktop, or buttons-free)
    return AppResponsive.value(context, 20);
  }

  @override
  State<AppFloatingNavigationBar> createState() =>
      _AppFloatingNavigationBarState();
}

class _AppFloatingNavigationBarState extends State<AppFloatingNavigationBar> {
  late double _displayIndex;

  @override
  void initState() {
    super.initState();
    _displayIndex = AppFloatingNavigationBar.lastKnownIndex.toDouble();
    if (_displayIndex != widget.selectedIndex.toDouble()) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() {
            _displayIndex = widget.selectedIndex.toDouble();
            AppFloatingNavigationBar.lastKnownIndex = widget.selectedIndex;
          });
        }
      });
    } else {
      AppFloatingNavigationBar.lastKnownIndex = widget.selectedIndex;
    }
  }

  @override
  void didUpdateWidget(covariant AppFloatingNavigationBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex) {
      setState(() {
        _displayIndex = widget.selectedIndex.toDouble();
        AppFloatingNavigationBar.lastKnownIndex = widget.selectedIndex;
      });
    }
  }

  void _onItemTapped(int index) {
    if (index == widget.selectedIndex) {
      final reselected = widget.onReselected;
      if (reselected != null) {
        reselected();
      } else {
        _scrollPageToTop();
      }
      return;
    }
    setState(() {
      _displayIndex = index.toDouble();
    });
    AppFloatingNavigationBar.lastKnownIndex = widget.selectedIndex;
    widget.onSelected(index);
  }

  /// Scrolls every scroll view of the page that uses the route's primary
  /// scroll controller back to the top.
  void _scrollPageToTop() {
    final controller = PrimaryScrollController.maybeOf(context);
    if (controller == null) return;
    final instant = MediaQuery.disableAnimationsOf(context);
    for (final position in controller.positions.toList()) {
      if (instant) {
        position.jumpTo(0);
      } else {
        position.animateTo(
          0,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
        );
      }
    }
  }

  static const _animationDuration = Duration(milliseconds: 320);

  @override
  Widget build(BuildContext context) {
    final gap = AppResponsive.value(context, 3);
    final selectedIndex = _displayIndex.round().clamp(
      0,
      widget.items.length - 1,
    );

    // Fixed-height bar: labels scale with the system text size up to 1.15.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: _buildBar(context, gap, selectedIndex),
    );
  }

  Widget _buildBar(BuildContext context, double gap, int selectedIndex) {
    return Container(
      height: AppResponsive.value(context, 60),
      padding: EdgeInsets.all(AppResponsive.value(context, 6)),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(100),
        boxShadow: [
          BoxShadow(
            color: AppColors.darkGreen.withValues(alpha: .15),
            blurRadius: 24,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final count = widget.items.length;
          final available = constraints.maxWidth - gap * (count - 1);
          // The active tab is a wider horizontal pill (81 at the 390 reference);
          // the remaining tabs share the rest of the width equally.
          final activeWidth = AppResponsive.value(
            context,
            81,
          ).clamp(0.0, available / 2);
          final inactiveWidth = (available - activeWidth) / (count - 1);
          final indicatorLeft = selectedIndex * (inactiveWidth + gap);

          return Stack(
            children: [
              // Smooth sliding indicator pill.
              AnimatedPositioned(
                duration: _animationDuration,
                curve: Curves.easeOutCubic,
                left: indicatorLeft,
                top: 0,
                bottom: 0,
                width: activeWidth,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.green,
                    borderRadius: BorderRadius.circular(100),
                  ),
                ),
              ),
              Row(
                children: [
                  for (var index = 0; index < count; index++) ...[
                    if (index > 0) SizedBox(width: gap),
                    AnimatedContainer(
                      duration: _animationDuration,
                      curve: Curves.easeOutCubic,
                      width: index == selectedIndex
                          ? activeWidth
                          : inactiveWidth,
                      child: _AppFloatingNavItem(
                        item: widget.items[index],
                        selected: index == selectedIndex,
                        onTap: () => _onItemTapped(index),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _AppFloatingNavItem extends StatelessWidget {
  const _AppFloatingNavItem({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final AppFloatingNavigationItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? Colors.white : AppColors.green;
    final icon = Icon(
      selected ? item.selectedIcon : item.icon,
      color: color,
      size: AppResponsive.value(context, 18),
    );
    // A plain Text merges with the theme's default text style, so the label
    // keeps the app font family.
    final label = Text(
      item.label,
      maxLines: 1,
      style: TextStyle(
        color: color,
        fontSize: AppResponsive.font(context, 12),
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      ),
    );

    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(100),
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: selected
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        icon,
                        SizedBox(width: AppResponsive.value(context, 4)),
                        label,
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        icon,
                        SizedBox(height: AppResponsive.value(context, 5)),
                        label,
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
