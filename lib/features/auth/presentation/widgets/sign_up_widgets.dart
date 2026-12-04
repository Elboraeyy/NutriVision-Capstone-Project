import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';

/// Confirm-password feedback under the field (Figma Sign Up, 206:5632).
class PasswordMatchHint extends StatelessWidget {
  const PasswordMatchHint({super.key, required this.matches});

  final bool matches;

  @override
  Widget build(BuildContext context) {
    final color = matches ? AppColors.darkGreen : AppColors.mutedGreen;
    return Row(
      children: [
        Icon(
          matches ? Icons.check_circle_outline : Icons.info_outline,
          color: matches ? AppColors.green : AppColors.mutedGreen,
          size: AppResponsive.value(context, 17),
        ),
        SizedBox(width: AppResponsive.value(context, 6)),
        Expanded(
          child: Text(
            matches
                ? 'Passwords match. You’re ready to go.'
                : 'Passwords must match.',
            style: TextStyle(
              color: color,
              fontSize: AppResponsive.font(context, 12.5),
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

/// Terms checkbox row: a rounded green box with a lime check and the
/// agreement text with bold document names. The whole row toggles.
class TermsAgreement extends StatelessWidget {
  const TermsAgreement({
    super.key,
    required this.accepted,
    required this.onToggle,
  });

  final bool accepted;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    const bold = TextStyle(
      color: AppColors.darkGreen,
      fontWeight: FontWeight.w700,
    );
    return Semantics(
      checked: accepted,
      child: InkWell(
        onTap: onToggle,
        borderRadius: BorderRadius.circular(v(8)),
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: v(4)),
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: v(22),
                height: v(22),
                decoration: BoxDecoration(
                  color: accepted ? AppColors.green : AppColors.surfaceGreen,
                  borderRadius: BorderRadius.circular(v(6)),
                  border: accepted
                      ? null
                      : Border.all(color: AppColors.borderGreen, width: 1.5),
                ),
                child: accepted
                    ? Icon(
                        Icons.check_rounded,
                        color: AppColors.lime,
                        size: v(17),
                      )
                    : null,
              ),
              SizedBox(width: v(10)),
              Expanded(
                child: Text.rich(
                  const TextSpan(
                    children: [
                      TextSpan(text: 'I agree to the '),
                      TextSpan(text: 'Terms of Service', style: bold),
                      TextSpan(text: ' and '),
                      TextSpan(text: 'Privacy Policy', style: bold),
                      TextSpan(text: '.'),
                    ],
                  ),
                  style: TextStyle(
                    color: AppColors.mutedGreen,
                    fontSize: AppResponsive.font(context, 12),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
