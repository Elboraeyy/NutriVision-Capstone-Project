/// Why an authentication action failed, independent of the auth provider.
enum AuthErrorCode {
  invalidCredentials,
  emailAlreadyInUse,
  weakPassword,
  invalidEmail,
  userDisabled,
  tooManyRequests,
  network,

  /// The user closed the Google account picker or popup.
  cancelled,

  /// The email already has an account with another sign-in method.
  accountExistsWithDifferentMethod,

  /// The sign-in method is not enabled or not available on this platform.
  unavailable,

  /// The saved session is no longer valid; the user must sign in again.
  sessionExpired,

  /// A sensitive action (deleting the account) needs a recent sign-in: the
  /// user must confirm their identity again first.
  requiresRecentLogin,
  unknown,
}

/// Authentication failure with a message that is safe to show to the user.
class AuthException implements Exception {
  const AuthException(this.message, {this.code = AuthErrorCode.unknown});

  final String message;
  final AuthErrorCode code;

  @override
  String toString() => message;
}
