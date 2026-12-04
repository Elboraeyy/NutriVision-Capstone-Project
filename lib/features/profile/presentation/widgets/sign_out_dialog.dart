import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';

/// Sign-out confirmation (Figma "Conditional dialog · Sign out
/// confirmation", 206:8432). Resolves to true when the user confirms, false
/// on Cancel or close, and null when dismissed by tapping outside.
Future<bool?> showSignOutConfirmationDialog(BuildContext context) {
  return showDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (_) => const SignOutConfirmationDialog(),
  );
}

/// The dialog body: title with a close button, explanation, a red "Sign out"
/// pill and a soft "Cancel" pill.
class SignOutConfirmationDialog extends StatelessWidget {
  const SignOutConfirmationDialog({super.key});

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    final buttonText = TextStyle(
      fontSize: AppResponsive.font(context, 16),
      fontWeight: FontWeight.w700,
    );
    return Dialog(
      backgroundColor: AppColors.cream,
      surfaceTintColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(horizontal: v(35), vertical: v(24)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(v(32))),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: v(320)),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(v(24), v(20), v(16), v(24)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      namesRoute: true,
                      child: Text(
                        'Sign out?',
                        style: TextStyle(
                          color: AppColors.darkGreen,
                          fontSize: AppResponsive.font(context, 20),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(false),
                    constraints: BoxConstraints.tight(Size.square(v(44))),
                    padding: EdgeInsets.zero,
                    icon: Container(
                      width: v(30),
                      height: v(30),
                      decoration: const BoxDecoration(
                        color: AppColors.surfaceGreen,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.close_rounded,
                        color: AppColors.mutedGreen,
                        size: v(18),
                      ),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: EdgeInsets.only(right: v(8)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(height: v(8)),
                    Text(
                      'You’ll be signed out of your NutriVision account. Your '
                      'data and preferences will be saved.',
                      style: TextStyle(
                        color: AppColors.mutedGreen,
                        fontSize: AppResponsive.font(context, 14),
                        height: 1.45,
                      ),
                    ),
                    SizedBox(height: v(20)),
                    SizedBox(
                      height: v(46),
                      child: FilledButton(
                        onPressed: () => Navigator.of(context).pop(true),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.errorRed,
                          foregroundColor: Colors.white,
                          shape: const StadiumBorder(),
                        ),
                        child: Text('Sign out', style: buttonText),
                      ),
                    ),
                    SizedBox(height: v(8)),
                    SizedBox(
                      height: v(46),
                      child: TextButton(
                        onPressed: () => Navigator.of(context).pop(false),
                        style: TextButton.styleFrom(
                          backgroundColor: AppColors.surfaceGreen,
                          foregroundColor: AppColors.darkGreen,
                          shape: const StadiumBorder(),
                        ),
                        child: Text(
                          'Cancel',
                          style: buttonText.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
