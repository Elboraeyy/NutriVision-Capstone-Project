import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/widgets/app_floating_navigation_bar.dart';
import 'dart:typed_data';
import '../../../../core/widgets/app_avatar.dart';

// Profile & Settings sections, matching the Figma "Profile & Settings" frame
// (206:6091) at the 390 reference width. See
// docs/figma/profile/profile-settings/design-notes.md.

/// Green, left-aligned Profile header: "NutriVision", title and subtitle,
/// with a curved backdrop that runs behind the floating profile card.
class ProfileHeader extends StatelessWidget {
  const ProfileHeader({super.key});

  /// Backdrop height below the status bar at the 390 reference width.
  static const double baseHeight = 153;

  /// Top of the floating profile card below the status bar.
  static const double cardTop = 122;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    final topInset = MediaQuery.paddingOf(context).top;
    final radius = Radius.circular(v(64));

    // Fixed-height header: text scales with the system setting up to 1.15.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: Container(
        width: double.infinity,
        height: topInset + v(baseHeight),
        padding: EdgeInsets.fromLTRB(v(20), topInset + v(4), v(20), 0),
        alignment: Alignment.topLeft,
        decoration: BoxDecoration(
          color: AppColors.green,
          borderRadius: BorderRadius.only(
            bottomLeft: radius,
            bottomRight: radius,
          ),
        ),
        child: SizedBox(
          // The text block ends 18 above the card at the 390 reference.
          height: v(cardTop - 4 - 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: v(28),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'NutriVision',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: AppResponsive.font(context, 15),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Align(
                  alignment: Alignment.bottomLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.bottomLeft,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            'Profile & settings.',
                            maxLines: 1,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: AppResponsive.font(context, 30),
                              fontWeight: FontWeight.w800,
                              height: 1.15,
                            ),
                          ),
                        ),
                        SizedBox(height: v(8)),
                        Text(
                          'Your nutrition, your way.',
                          maxLines: 1,
                          style: TextStyle(
                            color: AppColors.softGreen,
                            fontSize: AppResponsive.font(context, 14),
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

/// Floating profile card: avatar with a dark ring, name and subtitle.
class ProfileSummaryCard extends StatelessWidget {
  const ProfileSummaryCard({
    super.key,
    required this.name,
    this.subtitle = 'Your NutriVision profile',
    this.photo,
    this.onTap,
  });

  /// Card height at the 390 reference width.
  static const double baseHeight = 91;

  final String name;
  final String subtitle;

  /// The profile photo, when the user added one.
  final Uint8List? photo;

  /// Opens Edit profile.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    final avatarSize = v(64);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: Semantics(
        container: true,
        button: onTap != null,
        label: '$name. $subtitle',
        hint: onTap == null ? null : 'Edit your photo and name',
        excludeSemantics: true,
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Container(
            height: v(baseHeight),
            padding: EdgeInsets.symmetric(horizontal: v(16)),
            decoration: BoxDecoration(
              color: AppColors.surfaceGreen,
              borderRadius: BorderRadius.circular(v(30)),
            ),
            child: Row(
              children: [
                AppAvatar(size: avatarSize, photo: photo),
                SizedBox(width: v(14)),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.darkGreen,
                          fontSize: AppResponsive.font(context, 26),
                          fontWeight: FontWeight.w800,
                          height: 1.15,
                        ),
                      ),
                      SizedBox(height: v(4)),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.mutedGreen,
                          fontSize: AppResponsive.font(context, 14),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Configuration for a single row inside the Account settings card.
class ProfileSettingsOption {
  const ProfileSettingsOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.isDestructive = false,
    this.showTrailingArrow = true,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool isDestructive;
  final bool showTrailingArrow;
}

/// "Account settings" title and the card of setting rows with dividers.
class AccountSettingsSection extends StatelessWidget {
  const AccountSettingsSection({super.key, required this.options});

  final List<ProfileSettingsOption> options;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            'Account settings',
            style: TextStyle(
              color: AppColors.darkGreen,
              fontSize: AppResponsive.font(context, 18),
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        SizedBox(height: v(16)),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surfaceGreen,
            borderRadius: BorderRadius.circular(v(30)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var index = 0; index < options.length; index++) ...[
                _AccountSettingsRow(option: options[index]),
                if (index < options.length - 1)
                  Divider(
                    height: 1,
                    thickness: 1,
                    indent: v(16),
                    endIndent: v(16),
                    color: AppColors.borderGreen,
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _AccountSettingsRow extends StatelessWidget {
  const _AccountSettingsRow({required this.option});

  final ProfileSettingsOption option;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    final destructive = option.isDestructive;
    final titleColor = destructive ? AppColors.errorRed : AppColors.darkGreen;
    final subtitleColor = destructive
        ? AppColors.errorRed.withValues(alpha: .85)
        : AppColors.mutedGreen;
    final badgeColor = destructive
        ? AppColors.errorRed.withValues(alpha: .1)
        : AppColors.softGreen;
    final badgeSize = v(40);

    return Semantics(
      button: true,
      label: '${option.title}. ${option.subtitle}',
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: option.onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: v(82)),
            child: Padding(
              padding: EdgeInsets.fromLTRB(v(16), v(14), v(16), v(14)),
              child: Row(
                children: [
                  Container(
                    width: badgeSize,
                    height: badgeSize,
                    decoration: BoxDecoration(
                      color: badgeColor,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(option.icon, color: titleColor, size: v(20)),
                  ),
                  SizedBox(width: v(14)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          option.title,
                          style: TextStyle(
                            color: titleColor,
                            fontSize: AppResponsive.font(context, 14),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: v(4)),
                        Text(
                          option.subtitle,
                          style: TextStyle(
                            color: subtitleColor,
                            fontSize: AppResponsive.font(context, 12),
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (option.showTrailingArrow) ...[
                    SizedBox(width: v(8)),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: AppColors.darkGreen,
                      size: v(24),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shared floating bottom navigation bar anchored cleanly on all Profile routes.
class ProfileFloatingNavBar extends StatelessWidget {
  const ProfileFloatingNavBar({super.key, this.isProfileRoot = false});

  final bool isProfileRoot;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: AppResponsive.value(context, 14),
      right: AppResponsive.value(context, 14),
      bottom: AppFloatingNavigationBar.bottomOffset(context),
      child: AppFloatingNavigationBar(
        selectedIndex: 4,
        onSelected: (index) {
          switch (index) {
            case 0:
              context.go('/home');
              break;
            case 1:
              context.go('/meal-plan');
              break;
            case 2:
              context.go('/discover');
              break;
            case 3:
              context.go('/progress');
              break;
            case 4:
              if (!isProfileRoot) {
                context.go('/profile');
              }
              break;
          }
        },
      ),
    );
  }
}
