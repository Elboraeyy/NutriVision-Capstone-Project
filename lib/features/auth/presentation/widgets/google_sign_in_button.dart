import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/constants/app_assets.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';

/// Outlined "Continue with Google" pill that pairs with `AppActionButton`:
/// same height and stadium shape, green outline on the cream background.
class GoogleSignInButton extends StatelessWidget {
  const GoogleSignInButton({super.key, required this.onPressed});

  /// Null while a sign-in is in progress, which disables the button.
  final VoidCallback? onPressed;

  static const label = 'Continue with Google';

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return SizedBox(
      height: v(58),
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.darkGreen,
          backgroundColor: Colors.white,
          side: const BorderSide(color: AppColors.green, width: 1.4),
          padding: EdgeInsets.symmetric(horizontal: v(20)),
          shape: const StadiumBorder(),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ExcludeSemantics(
              child: SvgPicture.asset(
                AppAssets.googleLogo,
                width: v(20),
                height: v(20),
              ),
            ),
            SizedBox(width: v(12)),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: AppResponsive.font(context, 16),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "or" separator between the email form and the Google button.
class AuthOrDivider extends StatelessWidget {
  const AuthOrDivider({super.key});

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    const line = Expanded(child: Divider(color: AppColors.trackGreen));
    return Padding(
      padding: EdgeInsets.symmetric(vertical: v(14)),
      child: Row(
        children: [
          line,
          Padding(
            padding: EdgeInsets.symmetric(horizontal: v(12)),
            child: Text(
              'or',
              style: TextStyle(
                color: AppColors.mutedGreen,
                fontSize: AppResponsive.font(context, 13),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          line,
        ],
      ),
    );
  }
}
