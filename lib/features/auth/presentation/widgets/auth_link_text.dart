import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';

/// Inline auth link label (Figma Sign In / Sign Up): dark green, bold, no
/// underline. Uses the theme font.
class AuthLinkText extends StatelessWidget {
  const AuthLinkText({super.key, required this.text, this.fontSize = 14});

  final String text;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        color: AppColors.darkGreen,
        fontSize: AppResponsive.font(context, fontSize),
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

/// Footer prompt with an action, such as "New to NutriVision? Sign Up".
/// The whole line is one button with a 44 pt tap target.
class AuthFooterLink extends StatelessWidget {
  const AuthFooterLink({
    super.key,
    required this.prompt,
    required this.action,
    required this.onPressed,
  });

  final String prompt;
  final String action;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: AppColors.darkGreen,
          minimumSize: const Size(0, 44),
          padding: EdgeInsets.symmetric(
            horizontal: AppResponsive.value(context, 8),
          ),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(text: '$prompt  '),
              TextSpan(
                text: action,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ],
          ),
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.darkGreen,
            fontSize: AppResponsive.font(context, 13),
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
