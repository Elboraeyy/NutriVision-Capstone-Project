import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';

/// Green, left-aligned Water Tracker header matching the Figma "Screen header"
/// with its curved backdrop that runs behind the floating water summary card.
class WaterTrackerHeader extends StatelessWidget {
  const WaterTrackerHeader({
    super.key,
    required this.subtitle,
    required this.onBack,
    required this.onProfileTap,
    this.title = 'Every sip counts.',
    this.backLabel = 'Home',
  });

  /// Backdrop height below the status bar at the 390 reference width.
  static const double height = 178;

  /// Top of the floating summary card below the status bar.
  static const double cardTop = 114;

  final String title;
  final String subtitle;
  final String backLabel;
  final VoidCallback onBack;
  final VoidCallback onProfileTap;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final radius = Radius.circular(AppResponsive.value(context, 64));

    // Fixed-height header: text scales with the system setting up to 1.15.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: Container(
        width: double.infinity,
        height: topInset + AppResponsive.value(context, height),
        padding: EdgeInsets.fromLTRB(
          AppResponsive.value(context, 20),
          topInset + AppResponsive.value(context, 4),
          AppResponsive.value(context, 20),
          0,
        ),
        decoration: BoxDecoration(
          color: AppColors.green,
          borderRadius: BorderRadius.only(
            bottomLeft: radius,
            bottomRight: radius,
          ),
        ),
        alignment: Alignment.topLeft,
        child: SizedBox(
          // The text block ends 13 above the card at the 390 reference.
          height: AppResponsive.value(context, cardTop - 4 - 13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: AppResponsive.value(context, 40),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _BackAction(label: backLabel, onTap: onBack),
                    _ProfileAvatarButton(onTap: onProfileTap),
                  ],
                ),
              ),
              SizedBox(height: AppResponsive.value(context, 4)),
              // Title block fills the remaining fixed height and scales down
              // instead of overflowing on small phones or large text.
              Expanded(
                child: Align(
                  alignment: Alignment.topLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.topLeft,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: AppResponsive.font(context, 27),
                            fontWeight: FontWeight.w800,
                            height: 1.2,
                          ),
                        ),
                        SizedBox(height: AppResponsive.value(context, 4)),
                        Text(
                          subtitle,
                          maxLines: 1,
                          style: TextStyle(
                            color: AppColors.softGreen,
                            fontSize: AppResponsive.font(context, 12),
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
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

class _BackAction extends StatelessWidget {
  const _BackAction({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Back to $label',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: AppResponsive.value(context, 2),
            vertical: AppResponsive.value(context, 8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.arrow_back_rounded,
                color: Colors.white,
                size: AppResponsive.value(context, 20),
              ),
              SizedBox(width: AppResponsive.value(context, 10)),
              Text(
                label,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: AppResponsive.font(context, 13),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileAvatarButton extends StatelessWidget {
  const _ProfileAvatarButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final size = AppResponsive.value(context, 40);
    return Semantics(
      button: true,
      label: 'Open profile',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: AppColors.peach,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2),
          ),
          child: Icon(
            Icons.person_rounded,
            color: AppColors.green,
            size: AppResponsive.value(context, 22),
          ),
        ),
      ),
    );
  }
}
