import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_responsive.dart';
import 'app_motion.dart';

/// Green pill with a lime label and a lime icon circle, shared by the meals
/// and meal plan flows ("Edit entry", "Add to diary", "Confirm & save"). A
/// null [onPressed] renders it disabled.
class AppPrimaryPillButton extends StatelessWidget {
  const AppPrimaryPillButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final circle = AppResponsive.value(context, 36);
    return AppPressable(
      enabled: onPressed != null,
      child: Semantics(
        button: true,
        enabled: enabled,
        label: label,
        excludeSemantics: true,
        child: Material(
          color: enabled
              ? AppColors.green
              : AppColors.green.withValues(alpha: .6),
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: SizedBox(
              height: AppResponsive.value(context, 52),
              child: Padding(
                padding: EdgeInsets.only(
                  left: AppResponsive.value(context, 20),
                  right: AppResponsive.value(context, 8),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.lime,
                          fontSize: AppResponsive.font(context, 15),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Container(
                      width: circle,
                      height: circle,
                      decoration: const BoxDecoration(
                        color: AppColors.lime,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        icon,
                        color: AppColors.green,
                        size: AppResponsive.value(context, 20),
                      ),
                    ),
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
