import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_responsive.dart';
import '../../../../core/theme/app_system_ui.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../auth/presentation/bloc/auth_session_bloc.dart';
import '../../../onboarding/domain/entities/onboarding_profile.dart';
import '../../../onboarding/presentation/bloc/onboarding_bloc.dart';
import '../../domain/entities/profile_settings.dart';
import '../bloc/profile_bloc.dart';
import '../widgets/profile_widgets.dart';
import '../widgets/sign_out_dialog.dart';

/// Profile & Settings hub screen matching Figma node 185:6394.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _maybeProfileBloc(context)?.add(const ProfileStarted());
    });
  }

  ProfileBloc? _maybeProfileBloc(BuildContext context) {
    try {
      return BlocProvider.of<ProfileBloc>(context, listen: false);
    } catch (_) {
      return null;
    }
  }

  OnboardingProfile? _maybeOnboardingProfile(BuildContext context) {
    try {
      return BlocProvider.of<OnboardingBloc>(
        context,
        listen: true,
      ).state.profile;
    } catch (_) {
      return null;
    }
  }

  ProfileSettings? _maybeProfileSettings(BuildContext context) {
    try {
      return BlocProvider.of<ProfileBloc>(context, listen: true).state.settings;
    } catch (_) {
      return null;
    }
  }

  String _goalsSubtitle(OnboardingProfile? profile) {
    if (profile == null) return 'Daily targets, allergies & food choices';
    final targets = profile.effectiveTargets;
    final parts = <String>[
      if (profile.goal != null && profile.goal!.isNotEmpty) profile.goal!,
      '${targets.calories} kcal/day',
      if (profile.activeAllergies.isNotEmpty)
        '${profile.activeAllergies.length} allergen${profile.activeAllergies.length == 1 ? '' : 's'} avoided',
    ];
    return parts.join(' · ');
  }

  String _notificationsSubtitle(ProfileSettings? settings) {
    if (settings == null) return 'Meal logging & water reminders';
    final activeCount = [
      settings.mealReminders,
      settings.waterReminders,
      settings.weeklyInsights,
    ].where((v) => v).length;
    if (activeCount == 0) return 'All reminders paused';
    final mealLabel = settings.mealReminders
        ? (settings.mealScheduleLabel ??
              _formatTime(settings.reminderHour, settings.reminderMinute))
        : null;
    return mealLabel != null
        ? '$activeCount active · $mealLabel'
        : '$activeCount active reminder schedules';
  }

  String _formatTime(int hour, int minute) {
    final period = hour >= 12 ? 'PM' : 'AM';
    final displayHour = hour % 12 == 0 ? 12 : hour % 12;
    return '$displayHour:${minute.toString().padLeft(2, '0')} $period';
  }

  String _privacySubtitle(ProfileSettings? settings) {
    if (settings == null) return 'Your diary, data options & AI';
    return settings.allowAiContext
        ? 'Your diary, data export & AI on'
        : 'Your diary, data export & AI paused';
  }

  Future<void> _confirmAndSignOut(BuildContext context) async {
    final confirmed = await showSignOutConfirmationDialog(context);
    if (confirmed == true && context.mounted) {
      context.read<AuthSessionBloc>().add(const SignOutRequested());
    }
  }

  @override
  Widget build(BuildContext context) {
    final onboardingProfile = _maybeOnboardingProfile(context);
    final profileSettings = _maybeProfileSettings(context);
    final authState = context.watch<AuthSessionBloc>().state;
    final user = authState.user;
    final displayName = (user?.name.trim().isNotEmpty ?? false)
        ? user!.name.trim()
        : 'Guest';
    final summarySubtitle =
        user?.email ??
        (onboardingProfile != null
            ? '${onboardingProfile.effectiveTargets.calories} kcal · P ${onboardingProfile.effectiveTargets.proteinGrams}g daily goal'
            : 'Your NutriVision profile');

    final headerHeight = AppOverlayScaffold.contentTop(
      context,
      ProfileHeader.baseHeight,
    );
    final overlap = AppResponsive.value(
      context,
      ProfileSummaryCard.overlapOffset,
    );
    final cardHeight = AppResponsive.value(
      context,
      ProfileSummaryCard.baseHeight,
    );

    final options = [
      ProfileSettingsOption(
        icon: Icons.tune_rounded,
        title: 'Goals & Dietary Preferences',
        subtitle: _goalsSubtitle(onboardingProfile),
        onTap: () => context.pushNamed('profile-preferences'),
      ),
      ProfileSettingsOption(
        icon: Icons.notifications_none_rounded,
        title: 'Notifications Settings',
        subtitle: _notificationsSubtitle(profileSettings),
        onTap: () => context.pushNamed('profile-notifications'),
      ),
      ProfileSettingsOption(
        icon: Icons.verified_user_outlined,
        title: 'Privacy & Data Management',
        subtitle: _privacySubtitle(profileSettings),
        onTap: () => context.pushNamed('profile-privacy'),
      ),
      ProfileSettingsOption(
        icon: Icons.logout_rounded,
        title: 'Sign out',
        subtitle: 'Sign out of ${user?.email ?? 'your account'}',
        isDestructive: true,
        showTrailingArrow: false,
        onTap: () => _confirmAndSignOut(context),
      ),
    ];

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppSystemUi.greenHeader,
      child: BlocListener<AuthSessionBloc, AuthSessionState>(
        // A session that ended outside the app is handled app-wide by
        // AuthSessionGuard; this screen reacts only to its own sign-out.
        listenWhen: (previous, current) =>
            (previous.status != current.status &&
                current.status == AuthSessionStatus.signedOut &&
                current.signOutReason == AuthSignOutReason.userRequested) ||
            (current.message == AuthSessionBloc.signOutFailedMessage &&
                previous.message != current.message),
        listener: (context, state) {
          if (state.message == AuthSessionBloc.signOutFailedMessage) {
            AppToast.show(
              context,
              message: state.message!,
              type: AppToastType.error,
            );
            return;
          }
          AppToast.show(
            context,
            message: 'You have been logged out.',
            type: AppToastType.success,
          );
          context.go('/sign-in');
        },
        child: AppOverlayScaffold(
          header: const ProfileHeader(),
          foregrounds: [
            Positioned(
              top: headerHeight - overlap,
              left: AppResponsive.value(context, 20),
              right: AppResponsive.value(context, 20),
              child: ProfileSummaryCard(
                name: displayName,
                subtitle: summarySubtitle,
              ),
            ),
            const ProfileFloatingNavBar(isProfileRoot: true),
          ],
          body: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              AppResponsive.value(context, 20),
              headerHeight +
                  cardHeight -
                  overlap +
                  AppResponsive.value(context, 24),
              AppResponsive.value(context, 20),
              AppResponsive.value(context, 110),
            ),
            child: AccountSettingsSection(options: options),
          ),
        ),
      ),
    );
  }
}
