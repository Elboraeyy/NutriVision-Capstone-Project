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
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;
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
    if (index == widget.selectedIndex) return;
    setState(() {
      _displayIndex = index.toDouble();
    });
    AppFloatingNavigationBar.lastKnownIndex = widget.selectedIndex;
    widget.onSelected(index);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: AppResponsive.value(context, 54),
      padding: EdgeInsets.symmetric(
        horizontal: AppResponsive.value(context, 4),
        vertical: AppResponsive.value(context, 3),
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: AppColors.darkGreen.withValues(alpha: .12),
            blurRadius: 18,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final itemWidth = constraints.maxWidth / widget.items.length;
          final itemHeight = constraints.maxHeight;

          return Stack(
            children: [
              // Smooth sliding indicator pill
              AnimatedPositioned(
                duration: const Duration(milliseconds: 320),
                curve: Curves.easeOutCubic,
                left:
                    _displayIndex.clamp(
                      0.0,
                      (widget.items.length - 1).toDouble(),
                    ) *
                    itemWidth,
                top: 0,
                width: itemWidth,
                height: itemHeight,
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: AppResponsive.value(context, 3),
                    vertical: AppResponsive.value(context, 2),
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.green,
                      borderRadius: BorderRadius.circular(100),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.green.withValues(alpha: .24),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              // Navigation items row
              Row(
                children: List.generate(
                  widget.items.length,
                  (index) => Expanded(
                    child: _AppFloatingNavItem(
                      item: widget.items[index],
                      selected: _displayIndex.round() == index,
                      onTap: () => _onItemTapped(index),
                    ),
                  ),
                ),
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
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(100),
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              TweenAnimationBuilder<Color?>(
                tween: ColorTween(
                  end: selected ? Colors.white : AppColors.darkGreen,
                ),
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                builder: (context, color, _) {
                  return Icon(
                    selected ? item.selectedIcon : item.icon,
                    color: color,
                    size: AppResponsive.value(context, 18),
                  );
                },
              ),
              SizedBox(height: AppResponsive.value(context, 2)),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                style: TextStyle(
                  color: selected ? Colors.white : AppColors.darkGreen,
                  fontSize: AppResponsive.font(context, 8.5),
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                ),
                child: Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
