import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_responsive.dart';
import 'app_motion.dart';

/// Shared rounded primary action used across application features.
class AppActionButton extends StatelessWidget {
  const AppActionButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon = Icons.arrow_forward,
  });

  final String label;
  final VoidCallback? onPressed;

  /// Icon in the lime circle; defaults to a forward arrow.
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final scale = AppResponsive.scale(context);

    return AppPressable(
      enabled: onPressed != null,
      child: SizedBox(
        height: AppResponsive.value(context, 58),
        child: FilledButton(
          onPressed: onPressed,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.green,
            foregroundColor: AppColors.lime,
            padding: EdgeInsets.only(
              left: AppResponsive.value(context, 20),
              right: AppResponsive.value(context, 8),
            ),
            shape: const StadiumBorder(),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppResponsive.font(context, 16),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              SizedBox(width: AppResponsive.value(context, 8)),
              DecoratedBox(
                decoration: const BoxDecoration(
                  color: AppColors.lime,
                  shape: BoxShape.circle,
                ),
                child: SizedBox(
                  width: AppResponsive.value(context, 42),
                  height: AppResponsive.value(context, 42),
                  child: Icon(icon, color: AppColors.green, size: 20 * scale),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
