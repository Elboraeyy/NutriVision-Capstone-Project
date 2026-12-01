import '../../domain/entities/auth_exception.dart';

/// Maps Firebase Authentication and Google Sign-In error codes to
/// user-safe [AuthException]s. Raw provider messages are never shown.
abstract final class FirebaseAuthErrorMapper {
  static AuthException fromFirebaseCode(String code) {
    switch (code) {
      case 'invalid-credential':
      case 'invalid-login-credentials':
      case 'wrong-password':
      case 'user-not-found':
      case 'user-mismatch':
        return const AuthException(
          'Incorrect email or password.',
          code: AuthErrorCode.invalidCredentials,
        );
      case 'email-already-in-use':
        return const AuthException(
          'An account already exists for this email. Sign in instead.',
          code: AuthErrorCode.emailAlreadyInUse,
        );
      case 'weak-password':
        return const AuthException(
          'Choose a stronger password: at least 8 characters with letters '
          'and digits.',
          code: AuthErrorCode.weakPassword,
        );
      case 'invalid-email':
      case 'missing-email':
        return const AuthException(
          'Enter a valid email address.',
          code: AuthErrorCode.invalidEmail,
        );
      case 'user-disabled':
        return const AuthException(
          'This account has been disabled.',
          code: AuthErrorCode.userDisabled,
        );
      case 'too-many-requests':
      case 'quota-exceeded':
        return const AuthException(
          'Too many attempts. Please wait a few minutes and try again.',
          code: AuthErrorCode.tooManyRequests,
        );
      case 'network-request-failed':
      case 'web-network-request-failed':
        return const AuthException(
          'No internet connection. Check your connection and try again.',
          code: AuthErrorCode.network,
        );
      case 'account-exists-with-different-credential':
      case 'credential-already-in-use':
        return const AuthException(
          'This email already has an account. Sign in with your email and '
          'password.',
          code: AuthErrorCode.accountExistsWithDifferentMethod,
        );
      case 'popup-closed-by-user':
      case 'cancelled-popup-request':
      case 'web-context-cancelled':
      case 'user-cancelled':
        return const AuthException(
          'Sign-in was cancelled.',
          code: AuthErrorCode.cancelled,
        );
      case 'popup-blocked':
        return const AuthException(
          'Your browser blocked the Google sign-in window. Allow pop-ups for '
          'this site and try again.',
          code: AuthErrorCode.unavailable,
        );
      case 'requires-recent-login':
        return const AuthException(
          'Please sign in again to continue.',
          code: AuthErrorCode.requiresRecentLogin,
        );
      case 'user-token-expired':
      case 'invalid-user-token':
        return const AuthException(
          'Your session has expired. Please sign in again.',
          code: AuthErrorCode.sessionExpired,
        );
      case 'operation-not-allowed':
      case 'unauthorized-domain':
      case 'invalid-api-key':
      case 'app-not-authorized':
        return const AuthException(
          'This sign-in method is not available right now.',
          code: AuthErrorCode.unavailable,
        );
      // `internal-error` often reports a setup problem (SHA fingerprints, API
      // key restrictions, web popup), not the connection, so it gets the
      // general message rather than "No internet connection".
      case 'internal-error':
      default:
        return const AuthException(
          'Something went wrong. Please try again.',
          code: AuthErrorCode.unknown,
        );
    }
  }

  /// [code] is the `GoogleSignInExceptionCode` name, e.g. `canceled`.
  static AuthException fromGoogleCode(String code) {
    switch (code) {
      case 'canceled':
      case 'interrupted':
        return const AuthException(
          'Sign-in was cancelled.',
          code: AuthErrorCode.cancelled,
        );
      case 'clientConfigurationError':
      case 'providerConfigurationError':
      case 'uiUnavailable':
        return const AuthException(
          'Google sign-in is not available right now.',
          code: AuthErrorCode.unavailable,
        );
      default:
        return const AuthException(
          'Google sign-in failed. Please try again.',
          code: AuthErrorCode.unknown,
        );
    }
  }
}
