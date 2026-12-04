import 'auth_user.dart';

/// Outcome of a sign-in that may also create the account (Google).
class AuthSignInResult {
  const AuthSignInResult({
    required this.user,
    this.isNewUser = false,
    this.requiresTermsAcceptance = false,
  });

  final AuthUser user;

  /// True when this sign-in created the account, so onboarding should start.
  final bool isNewUser;

  /// True when a new account still needs the user to accept the terms
  /// before registration is complete.
  final bool requiresTermsAcceptance;
}
