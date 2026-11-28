import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/widgets/app_floating_navigation_bar.dart';

/// Green rounded header for the Profile & Settings screen (Figma 185:6394).
class ProfileHeader extends StatelessWidget {
  const ProfileHeader({super.key});

  static const double baseHeight = 165;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;

    return Container(
      height: topInset + AppResponsive.value(context, baseHeight),
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        AppResponsive.value(context, 22),
        topInset + AppResponsive.value(context, 14),
        AppResponsive.value(context, 22),
        AppResponsive.value(context, 24),
      ),
      decoration: BoxDecoration(
        color: AppColors.green,
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(AppResponsive.value(context, 38)),
          bottomRight: Radius.circular(AppResponsive.value(context, 38)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'NutriVision',
            style: TextStyle(
              color: Colors.white,
              fontSize: AppResponsive.font(context, 14),
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 8)),
          Align(
            alignment: Alignment.center,
            child: Text(
              'Profile & settings.',
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white,
                fontSize: AppResponsive.font(context, 28),
                fontWeight: FontWeight.w800,
                height: 1.1,
              ),
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 4)),
          Align(
            alignment: Alignment.center,
            child: Text(
              'Your nutrition, your way.',
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColors.softGreen,
                fontSize: AppResponsive.font(context, 12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Floating profile card displaying avatar, user name, and live subtitle.
class ProfileSummaryCard extends StatelessWidget {
  const ProfileSummaryCard({
    super.key,
    required this.name,
    required this.subtitle,
  });

  static const double baseHeight = 98;
  static const double overlapOffset = 36;

  final String name;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final avatarSize = AppResponsive.value(context, 64);

    return Container(
      constraints: BoxConstraints(
        minHeight: AppResponsive.value(context, baseHeight),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: AppResponsive.value(context, 18),
        vertical: AppResponsive.value(context, 16),
      ),
      decoration: BoxDecoration(
        color: AppColors.softGreen,
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 24)),
      ),
      child: Row(
        children: [
          Semantics(
            label: '$name profile avatar',
            child: Container(
              width: avatarSize,
              height: avatarSize,
              decoration: BoxDecoration(
                color: AppColors.peach,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.darkGreen, width: 1.5),
              ),
              child: Center(
                child: Icon(
                  Icons.person_rounded,
                  color: AppColors.green,
                  size: AppResponsive.value(context, 34),
                ),
              ),
            ),
          ),
          SizedBox(width: AppResponsive.value(context, 18)),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.darkGreen,
                    fontSize: AppResponsive.font(context, 24),
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                  ),
                ),
                SizedBox(height: AppResponsive.value(context, 4)),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.mutedGreen,
                    fontSize: AppResponsive.font(context, 12),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Configuration for a single row inside the Account Settings card.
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

/// Account settings section with soft-green rounded container and circular icon badges.
class AccountSettingsSection extends StatelessWidget {
  const AccountSettingsSection({super.key, required this.options});

  final List<ProfileSettingsOption> options;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Account settings',
          style: TextStyle(
            color: AppColors.darkGreen,
            fontSize: AppResponsive.font(context, 16),
            fontWeight: FontWeight.w800,
          ),
        ),
        SizedBox(height: AppResponsive.value(context, 12)),
        Container(
          decoration: BoxDecoration(
            color: AppColors.softGreen,
            borderRadius: BorderRadius.circular(
              AppResponsive.value(context, 24),
            ),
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
                    indent: AppResponsive.value(context, 18),
                    endIndent: AppResponsive.value(context, 18),
                    color: AppColors.borderGreen.withValues(alpha: .55),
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
    final titleColor = option.isDestructive
        ? AppColors.errorRed
        : AppColors.darkGreen;
    final subtitleColor = option.isDestructive
        ? AppColors.errorRed.withValues(alpha: .85)
        : AppColors.mutedGreen;
    final badgeBackground = option.isDestructive
        ? AppColors.errorRed.withValues(alpha: .12)
        : AppColors.borderGreen.withValues(alpha: .35);
    final badgeSize = AppResponsive.value(context, 42);

    return Semantics(
      button: true,
      label: option.title,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: option.onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: AppResponsive.value(context, 18),
              vertical: AppResponsive.value(context, 16),
            ),
            child: Row(
              children: [
                Container(
                  width: badgeSize,
                  height: badgeSize,
                  decoration: BoxDecoration(
                    color: badgeBackground,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    option.icon,
                    color: titleColor,
                    size: AppResponsive.value(context, 20),
                  ),
                ),
                SizedBox(width: AppResponsive.value(context, 14)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        option.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: titleColor,
                          fontSize: AppResponsive.font(context, 14),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: AppResponsive.value(context, 3)),
                      Text(
                        option.subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: subtitleColor,
                          fontSize: AppResponsive.font(context, 11),
                          height: 1.25,
                        ),
                      ),
                    ],
                  ),
                ),
                if (option.showTrailingArrow) ...[
                  SizedBox(width: AppResponsive.value(context, 8)),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.darkGreen,
                    size: AppResponsive.value(context, 20),
                  ),
                ],
              ],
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
