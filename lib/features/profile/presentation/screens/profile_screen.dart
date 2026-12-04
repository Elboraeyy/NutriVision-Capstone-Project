import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_responsive.dart';
import '../../../../core/theme/app_system_ui.dart';
import '../../../../core/widgets/app_floating_navigation_bar.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../auth/presentation/bloc/auth_session_bloc.dart';
import '../bloc/profile_bloc.dart';
import '../widgets/profile_widgets.dart';
import '../widgets/sign_out_dialog.dart';
import '../../../../core/utils/display_name.dart';
import '../bloc/profile_identity_bloc.dart';
import '../../../../core/widgets/app_motion.dart';

/// Profile & Settings tab (Figma "Profile & Settings", 206:6091): the
/// profile card and the account settings entries, including sign out.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  @override
  void initState() {
    super.initState();
    // Loads the settings the sub-screens edit.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        BlocProvider.of<ProfileBloc>(
          context,
          listen: false,
        ).add(const ProfileStarted());
      } on FlutterError {
        // No profile state above (isolated tests).
      }
    });
  }

  Future<void> _confirmAndSignOut() async {
    final confirmed = await showSignOutConfirmationDialog(context);
    if (confirmed == true && mounted) {
      context.read<AuthSessionBloc>().add(const SignOutRequested());
    }
  }

  Uint8List? _photo(BuildContext context) {
    try {
      return context.select((ProfileIdentityBloc b) => b.state.photo);
    } catch (_) {
      return null;
    }
  }

  void _open(String routeName) =>
      GoRouter.maybeOf(context)?.pushNamed(routeName);

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    final user = context.watch<AuthSessionBloc>().state.user;
    final name = user?.name.trim() ?? '';
    final cardTop = AppOverlayScaffold.contentTop(
      context,
      ProfileHeader.cardTop,
    );

    final options = [
      ProfileSettingsOption(
        icon: Icons.person_outline_rounded,
        title: 'Edit profile',
        subtitle: 'Your photo and name',
        onTap: () => _open('profile-edit'),
      ),
      ProfileSettingsOption(
        icon: Icons.tune_rounded,
        title: 'Goals & Dietary Preferences',
        subtitle: 'Daily targets, allergies & food choices',
        onTap: () => _open('profile-preferences'),
      ),
      ProfileSettingsOption(
        icon: Icons.notifications_none_rounded,
        title: 'Notifications Settings',
        subtitle: 'Meal logging & water reminders',
        onTap: () => _open('profile-notifications'),
      ),
      ProfileSettingsOption(
        icon: Icons.verified_user_outlined,
        title: 'Privacy & Data Management',
        subtitle: 'Your diary, data options & AI',
        onTap: () => _open('profile-privacy'),
      ),
      ProfileSettingsOption(
        icon: Icons.logout_rounded,
        title: 'Sign out',
        subtitle: 'Sign out of your account',
        isDestructive: true,
        showTrailingArrow: false,
        onTap: _confirmAndSignOut,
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
          // Signing out while offline leaves recent changes queued on the
          // device: say so instead of the plain confirmation.
          final unsynced =
              state.message == AuthSessionBloc.unsyncedChangesMessage;
          AppToast.show(
            context,
            message: unsynced ? state.message! : 'You have been logged out.',
            type: unsynced ? AppToastType.warning : AppToastType.success,
          );
          GoRouter.maybeOf(context)?.go('/sign-in');
        },
        child: AppOverlayScaffold(
          header: const ProfileHeader(),
          body: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              v(20),
              cardTop + v(ProfileSummaryCard.baseHeight) + v(33),
              v(20),
              AppFloatingNavigationBar.bottomOffset(context) + v(96),
            ),
            child: AppEntrance(
              index: 1,
              child: AccountSettingsSection(options: options),
            ),
          ),
          foregrounds: [
            Positioned(
              top: cardTop,
              left: v(20),
              right: v(20),
              child: ProfileSummaryCard(
                name: name.isEmpty ? 'Guest' : displayName(name),
                photo: _photo(context),
                onTap: () => _open('profile-edit'),
              ),
            ),
            const ProfileFloatingNavBar(isProfileRoot: true),
          ],
        ),
      ),
    );
  }
}
