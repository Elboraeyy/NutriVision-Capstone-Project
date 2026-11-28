import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';

/// Confirmation dialog shown before signing out (Figma node 185:6380).
Future<bool?> showSignOutConfirmationDialog(BuildContext context) {
  return showDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (dialogCtx) {
      return Dialog(
        backgroundColor: AppColors.cream,
        insetPadding: EdgeInsets.symmetric(
          horizontal: AppResponsive.value(dialogCtx, 24),
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            AppResponsive.value(dialogCtx, 30),
          ),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: AppResponsive.value(dialogCtx, 360),
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              AppResponsive.value(dialogCtx, 22),
              AppResponsive.value(dialogCtx, 20),
              AppResponsive.value(dialogCtx, 22),
              AppResponsive.value(dialogCtx, 22),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Text(
                        'Sign out?',
                        style: TextStyle(
                          color: AppColors.darkGreen,
                          fontSize: AppResponsive.font(dialogCtx, 21),
                          fontWeight: FontWeight.w800,
                          height: 1.15,
                        ),
                      ),
                    ),
                    Semantics(
                      button: true,
                      label: 'Close dialog',
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => Navigator.of(dialogCtx).pop(false),
                          borderRadius: BorderRadius.circular(20),
                          child: Ink(
                            width: AppResponsive.value(dialogCtx, 32),
                            height: AppResponsive.value(dialogCtx, 32),
                            decoration: BoxDecoration(
                              color: AppColors.softGreen.withValues(
                                alpha: 0.72,
                              ),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.close_rounded,
                              size: AppResponsive.value(dialogCtx, 18),
                              color: AppColors.mutedGreen,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: AppResponsive.value(dialogCtx, 12)),
                Text(
                  'You can sign back in anytime. Your meals, hydration logs, goals, and saved recipes remain saved on this device.',
                  style: TextStyle(
                    color: AppColors.mutedGreen,
                    fontSize: AppResponsive.font(dialogCtx, 13.5),
                    height: 1.4,
                  ),
                ),
                SizedBox(height: AppResponsive.value(dialogCtx, 20)),
                SizedBox(
                  height: AppResponsive.value(dialogCtx, 50),
                  child: FilledButton(
                    onPressed: () => Navigator.of(dialogCtx).pop(true),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.errorRed,
                      foregroundColor: Colors.white,
                      shape: const StadiumBorder(),
                    ),
                    child: Text(
                      'Sign out',
                      style: TextStyle(
                        fontSize: AppResponsive.font(dialogCtx, 14.5),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                SizedBox(height: AppResponsive.value(dialogCtx, 10)),
                SizedBox(
                  height: AppResponsive.value(dialogCtx, 50),
                  child: TextButton(
                    onPressed: () => Navigator.of(dialogCtx).pop(false),
                    style: TextButton.styleFrom(
                      backgroundColor: AppColors.softGreen.withValues(
                        alpha: 0.75,
                      ),
                      foregroundColor: AppColors.darkGreen,
                      shape: const StadiumBorder(),
                    ),
                    child: Text(
                      'Cancel',
                      style: TextStyle(
                        fontSize: AppResponsive.font(dialogCtx, 14.5),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
