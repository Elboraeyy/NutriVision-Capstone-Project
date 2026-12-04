import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/widgets/app_toast.dart';
import '../../../onboarding/presentation/bloc/onboarding_bloc.dart';
import '../bloc/auth_session_bloc.dart';
import '../widgets/terms_consent_dialog.dart';

/// Shared reactions of the auth screens to session changes.
abstract final class AuthNavigation {
  /// Only the visible auth screen reacts, so a screen underneath (Sign In
  /// below a pushed Sign Up) does not navigate or toast a second time.
  static bool isActive(BuildContext context) =>
      ModalRoute.of(context)?.isCurrent ?? true;

  /// New accounts start onboarding. Returning users go through Splash,
  /// which sends them Home or back into onboarding depending on whether
  /// they finished it.
  static void afterSignIn(BuildContext context, AuthSessionState state) {
    if (state.isNewUser) {
      AppToast.show(
        context,
        message: 'Account created. Let’s personalize your plan.',
        type: AppToastType.success,
      );
      context.read<OnboardingBloc>().add(const OnboardingReset());
      // Replaces the auth screens: the account exists now, so going back
      // must not reopen the filled Sign Up form (owner report, 2026-12-03).
      context.goNamed('onboarding-goal');
      return;
    }
    final name = state.user?.name;
    AppToast.show(
      context,
      message: 'Welcome back${name == null ? '' : ', $name'}!',
      type: AppToastType.success,
    );
    context.go('/splash');
  }

  /// A new Google account must accept the terms before registration
  /// completes; declining removes the account.
  static Future<void> askForTerms(BuildContext context) async {
    final bloc = context.read<AuthSessionBloc>();
    final accepted = await showTermsConsentDialog(context);
    bloc.add(accepted ? const TermsAccepted() : const TermsDeclined());
  }

  /// Toast type for a message shown while signed out.
  static AppToastType signedOutMessageType(String message) => switch (message) {
    AuthSessionBloc.termsDeclinedMessage ||
    AuthSessionBloc.termsRequiredMessage => AppToastType.info,
    AuthSessionBloc.sessionEndedMessage ||
    AuthSessionBloc.unsyncedChangesMessage => AppToastType.warning,
    _ => AppToastType.success,
  };
}
