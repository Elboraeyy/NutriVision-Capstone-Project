import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';

/// Asks a new Google user to accept the terms before the account is
/// created. Returns true only when the user accepts; dismissing is a
/// decline. Styled like the reset-password dialog.
Future<bool> showTermsConsentDialog(BuildContext context) async {
  final accepted = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      final bold = TextStyle(
        color: AppColors.darkGreen,
        fontWeight: FontWeight.w700,
        fontSize: AppResponsive.font(dialogContext, 14),
      );
      return AlertDialog(
        backgroundColor: AppColors.cream,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text(
          'One last step',
          style: TextStyle(
            color: AppColors.darkGreen,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text.rich(
          TextSpan(
            style: TextStyle(
              color: AppColors.mutedGreen,
              fontSize: AppResponsive.font(dialogContext, 14),
              height: 1.4,
            ),
            children: [
              const TextSpan(
                text: 'To create your NutriVision account, please accept the ',
              ),
              TextSpan(text: 'Terms of Service', style: bold),
              const TextSpan(text: ' and '),
              TextSpan(text: 'Privacy Policy', style: bold),
              const TextSpan(text: '.'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text(
              'Cancel',
              style: TextStyle(color: AppColors.mutedGreen),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.green),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Accept & continue'),
          ),
        ],
      );
    },
  );
  return accepted ?? false;
}
