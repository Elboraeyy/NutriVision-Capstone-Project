import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/auth_exception.dart';
import '../../domain/entities/auth_user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/usecases/mark_welcome_seen.dart';
import '../../domain/usecases/respond_to_terms.dart';
import '../../domain/usecases/restore_session.dart';
import '../../domain/usecases/revalidate_session.dart';
import '../../domain/usecases/send_password_reset_email.dart';
import '../../domain/usecases/sign_in.dart';
import '../../domain/usecases/sign_in_with_google.dart';
import '../../domain/usecases/sign_out.dart';
import '../../domain/usecases/sign_up.dart';

enum AuthSessionStatus {
  signedOut,
  loading,
  signedIn,
  failure,

  /// A new Google account must accept the terms before registration
  /// completes. The visible auth screen asks the user.
  termsRequired,
}

/// Why the session ended, set on the `signedOut` state that reports it.
enum AuthSignOutReason {
  /// The user signed out in the app.
  userRequested,

  /// The session ended outside the app's own actions: the account was
  /// disabled or deleted, or its session was revoked.
  sessionEnded,

  /// The user deleted their account in the app.
  accountDeleted,
}

class AuthSessionState {
  const AuthSessionState({
    this.status = AuthSessionStatus.signedOut,
    this.user,
    this.hasSeenWelcome = false,
    this.isNewUser = false,
    this.message,
    this.signOutReason,
  });

  final AuthSessionStatus status;
  final AuthUser? user;
  final bool hasSeenWelcome;

  /// True right after an account was created (email sign-up or a first
  /// Google sign-in), so the screens start onboarding instead of Home.
  final bool isNewUser;
  final String? message;

  /// Set only on the state that reports a sign-out; like [message], it is
  /// not carried into later states.
  final AuthSignOutReason? signOutReason;

  AuthSessionState copyWith({
    AuthSessionStatus? status,
    AuthUser? user,
    bool? hasSeenWelcome,
    bool? isNewUser,
    String? message,
    bool clearUser = false,
  }) {
    return AuthSessionState(
      status: status ?? this.status,
      user: clearUser ? null : user ?? this.user,
      hasSeenWelcome: hasSeenWelcome ?? this.hasSeenWelcome,
      isNewUser: isNewUser ?? this.isNewUser,
      message: message,
    );
  }
}

abstract class AuthSessionEvent {
  const AuthSessionEvent();
}

class SignInRequested extends AuthSessionEvent {
  const SignInRequested({required this.email, required this.password});

  final String email;
  final String password;
}

class SignUpRequested extends AuthSessionEvent {
  const SignUpRequested({
    required this.name,
    required this.email,
    required this.password,
  });

  final String name;
  final String email;
  final String password;
}

class SignOutRequested extends AuthSessionEvent {
  const SignOutRequested();
}

class AuthSessionRestoreRequested extends AuthSessionEvent {
  const AuthSessionRestoreRequested();
}

class WelcomeSeenMarked extends AuthSessionEvent {
  const WelcomeSeenMarked();
}

class GoogleSignInRequested extends AuthSessionEvent {
  const GoogleSignInRequested({this.termsAccepted = false});

  /// True when the user already accepted the terms on this screen (Sign Up).
  final bool termsAccepted;
}

/// The user accepted the terms for a pending Google registration.
class TermsAccepted extends AuthSessionEvent {
  const TermsAccepted();
}

/// The user declined the terms: a new Google account is removed; a
/// returning one is only signed out.
class TermsDeclined extends AuthSessionEvent {
  const TermsDeclined();
}

/// Sends a password reset link to [email].
class PasswordResetEmailRequested extends AuthSessionEvent {
  const PasswordResetEmailRequested({required this.email});

  final String email;
}

/// Asks the server whether the signed-in account is still valid (for
/// example when the app returns to the foreground).
class AuthSessionRevalidateRequested extends AuthSessionEvent {
  const AuthSessionRevalidateRequested();
}

/// The session changed outside the app's own actions (for example the
/// account was disabled or signed out on the server).
class _AuthUserChanged extends AuthSessionEvent {
  const _AuthUserChanged(this.user);

  final AuthUser? user;
}

class AuthSessionBloc extends Bloc<AuthSessionEvent, AuthSessionState> {
  AuthSessionBloc({
    required AuthRepository repository,
    required SignIn signIn,
    required SignUp signUp,
    required SignOut signOut,
    SignInWithGoogle? signInWithGoogle,
    SendPasswordResetEmail? sendPasswordResetEmail,
    AcceptTerms? acceptTerms,
    DeclineTerms? declineTerms,
    RevalidateSession? revalidateSession,
    MarkWelcomeSeen? markWelcomeSeen,
    RestoreSession? restoreSession,
  }) : _repository = repository,
       _signIn = signIn,
       _signUp = signUp,
       _signOut = signOut,
       _signInWithGoogle = signInWithGoogle ?? SignInWithGoogle(repository),
       _sendPasswordResetEmail =
           sendPasswordResetEmail ?? SendPasswordResetEmail(repository),
       _acceptTerms = acceptTerms ?? AcceptTerms(repository),
       _declineTerms = declineTerms ?? DeclineTerms(repository),
       _revalidateSession = revalidateSession ?? RevalidateSession(repository),
       _markWelcomeSeen = markWelcomeSeen ?? MarkWelcomeSeen(repository),
       _restoreSession = restoreSession ?? RestoreSession(repository),
       super(
         AuthSessionState(
           user: repository.currentUser,
           hasSeenWelcome: repository.hasSeenWelcome,
         ),
       ) {
    on<AuthSessionRestoreRequested>(_onAuthSessionRestoreRequested);
    on<SignInRequested>(_onSignInRequested);
    on<SignUpRequested>(_onSignUpRequested);
    on<GoogleSignInRequested>(_onGoogleSignInRequested);
    on<TermsAccepted>(_onTermsAccepted);
    on<TermsDeclined>(_onTermsDeclined);
    on<SignOutRequested>(_onSignOutRequested);
    on<WelcomeSeenMarked>(_onWelcomeSeenMarked);
    on<PasswordResetEmailRequested>(_onPasswordResetEmailRequested);
    on<AuthSessionRevalidateRequested>(_onRevalidateRequested);
    on<_AuthUserChanged>(_onAuthUserChanged);
    _userSub = repository.userChanges.listen((user) {
      if (!isClosed) add(_AuthUserChanged(user));
    });
  }

  /// Shown after a reset request; it does not reveal whether the email has
  /// an account.
  static const passwordResetSentMessage =
      'If an account exists for this email, we sent a link to reset your '
      'password.';

  /// Shown when the user declines the terms for a new Google account.
  static const termsDeclinedMessage =
      'No account was created. Accept the terms to sign up with Google.';

  /// Shown when the user declines the terms for an existing Google account
  /// whose acceptance is not recorded.
  static const termsRequiredMessage =
      'You need to accept the terms to continue.';

  /// Shown when the account was disabled or deleted, or its session was
  /// revoked, outside the app.
  static const sessionEndedMessage =
      'Your session ended. Please sign in again.';

  /// Shown after the user deleted their account.
  static const accountDeletedMessage =
      'Your account and all of its data were deleted.';

  /// Shown after signing out while some changes had not synced (offline).
  static const unsyncedChangesMessage =
      "Some recent changes haven't synced yet. They'll sync the next time "
      'you sign in on this device while online.';

  /// Shown when signing out fails; the user stays signed in.
  static const signOutFailedMessage =
      "We couldn't sign you out. Check your connection and try again.";

  final SignIn _signIn;
  final SignUp _signUp;
  final SignOut _signOut;
  final SignInWithGoogle _signInWithGoogle;
  final SendPasswordResetEmail _sendPasswordResetEmail;
  final AcceptTerms _acceptTerms;
  final DeclineTerms _declineTerms;
  final RevalidateSession _revalidateSession;
  final MarkWelcomeSeen _markWelcomeSeen;
  final RestoreSession _restoreSession;
  final AuthRepository _repository;
  StreamSubscription<AuthUser?>? _userSub;

  /// Number of the app's own session-ending actions in progress (sign-out,
  /// declining the terms, restoring the session), so their session events
  /// are not treated as an outside sign-out.
  int _ownActions = 0;

  /// True while an auth request runs; further requests are ignored so a
  /// double tap cannot submit twice.
  bool get _isBusy => state.status == AuthSessionStatus.loading;

  static String _messageFor(Object error) =>
      error.toString().replaceFirst('Exception: ', '');

  Future<T> _asOwnAction<T>(Future<T> Function() action) async {
    _ownActions++;
    try {
      return await action();
    } finally {
      _ownActions--;
    }
  }

  Future<void> _onAuthSessionRestoreRequested(
    AuthSessionRestoreRequested event,
    Emitter<AuthSessionState> emit,
  ) async {
    emit(state.copyWith(status: AuthSessionStatus.loading, message: null));
    try {
      await _asOwnAction(_restoreSession.call);
      final user = _repository.currentUser;
      emit(
        AuthSessionState(
          status: user == null
              ? AuthSessionStatus.signedOut
              : AuthSessionStatus.signedIn,
          user: user,
          hasSeenWelcome: _repository.hasSeenWelcome,
        ),
      );
    } catch (error) {
      emit(
        state.copyWith(
          status: AuthSessionStatus.failure,
          message: error.toString(),
        ),
      );
    }
  }

  Future<void> _onSignInRequested(
    SignInRequested event,
    Emitter<AuthSessionState> emit,
  ) async {
    if (_isBusy) return;
    emit(state.copyWith(status: AuthSessionStatus.loading, message: null));
    try {
      final user = await _signIn(email: event.email, password: event.password);
      emit(
        state.copyWith(
          status: AuthSessionStatus.signedIn,
          user: user,
          hasSeenWelcome: true,
          isNewUser: false,
          message: null,
        ),
      );
    } catch (error) {
      emit(
        state.copyWith(
          status: AuthSessionStatus.failure,
          message: _messageFor(error),
        ),
      );
    }
  }

  Future<void> _onGoogleSignInRequested(
    GoogleSignInRequested event,
    Emitter<AuthSessionState> emit,
  ) async {
    if (_isBusy) return;
    emit(state.copyWith(status: AuthSessionStatus.loading, message: null));
    try {
      final result = await _signInWithGoogle(
        termsAccepted: event.termsAccepted,
      );
      emit(
        state.copyWith(
          status: result.requiresTermsAcceptance
              ? AuthSessionStatus.termsRequired
              : AuthSessionStatus.signedIn,
          user: result.user,
          hasSeenWelcome: true,
          isNewUser: result.isNewUser,
          message: null,
        ),
      );
    } on AuthException catch (error) {
      if (error.code == AuthErrorCode.cancelled) {
        // Closing the account picker is not an error; stay on the screen.
        emit(
          state.copyWith(
            status: AuthSessionStatus.signedOut,
            clearUser: true,
            message: null,
          ),
        );
        return;
      }
      emit(
        state.copyWith(
          status: AuthSessionStatus.failure,
          message: error.message,
        ),
      );
    } catch (error) {
      emit(
        state.copyWith(
          status: AuthSessionStatus.failure,
          message: _messageFor(error),
        ),
      );
    }
  }

  Future<void> _onSignUpRequested(
    SignUpRequested event,
    Emitter<AuthSessionState> emit,
  ) async {
    if (_isBusy) return;
    emit(state.copyWith(status: AuthSessionStatus.loading, message: null));
    try {
      final user = await _signUp(
        name: event.name,
        email: event.email,
        password: event.password,
      );
      emit(
        state.copyWith(
          status: AuthSessionStatus.signedIn,
          user: user,
          hasSeenWelcome: true,
          isNewUser: true,
          message: null,
        ),
      );
    } catch (error) {
      emit(
        state.copyWith(
          status: AuthSessionStatus.failure,
          message: _messageFor(error),
        ),
      );
    }
  }

  Future<void> _onSignOutRequested(
    SignOutRequested event,
    Emitter<AuthSessionState> emit,
  ) async {
    if (_isBusy) return;
    final previous = state;
    emit(previous.copyWith(status: AuthSessionStatus.loading, message: null));
    try {
      await _asOwnAction(_signOut.call);
    } catch (_) {
      // Still signed in: restore the previous state and tell the user.
      emit(previous.copyWith(message: signOutFailedMessage));
      return;
    }
    emit(
      AuthSessionState(
        status: AuthSessionStatus.signedOut,
        hasSeenWelcome: _repository.hasSeenWelcome,
        signOutReason: AuthSignOutReason.userRequested,
        message: _repository.lastSignOutLeftUnsyncedChanges
            ? unsyncedChangesMessage
            : null,
      ),
    );
  }

  Future<void> _onWelcomeSeenMarked(
    WelcomeSeenMarked event,
    Emitter<AuthSessionState> emit,
  ) async {
    await _markWelcomeSeen();
    emit(state.copyWith(hasSeenWelcome: true));
  }

  Future<void> _onTermsAccepted(
    TermsAccepted event,
    Emitter<AuthSessionState> emit,
  ) async {
    if (_isBusy) return;
    // A returning account keeps isNewUser false, so it is not sent back
    // through onboarding.
    final isNewUser = state.isNewUser;
    emit(state.copyWith(status: AuthSessionStatus.loading, message: null));
    try {
      final user = await _acceptTerms();
      emit(
        state.copyWith(
          status: AuthSessionStatus.signedIn,
          user: user,
          hasSeenWelcome: true,
          isNewUser: isNewUser,
          message: null,
        ),
      );
    } catch (error) {
      emit(
        AuthSessionState(
          status: AuthSessionStatus.failure,
          hasSeenWelcome: _repository.hasSeenWelcome,
          message: _messageFor(error),
        ),
      );
    }
  }

  Future<void> _onTermsDeclined(
    TermsDeclined event,
    Emitter<AuthSessionState> emit,
  ) async {
    if (_isBusy) return;
    final isNewUser = state.isNewUser;
    emit(state.copyWith(status: AuthSessionStatus.loading, message: null));
    try {
      await _asOwnAction(_declineTerms.call);
    } catch (_) {
      // The repository already signed the device out.
    }
    emit(
      AuthSessionState(
        status: AuthSessionStatus.signedOut,
        hasSeenWelcome: _repository.hasSeenWelcome,
        message: isNewUser ? termsDeclinedMessage : termsRequiredMessage,
      ),
    );
  }

  Future<void> _onPasswordResetEmailRequested(
    PasswordResetEmailRequested event,
    Emitter<AuthSessionState> emit,
  ) async {
    if (_isBusy) return;
    emit(state.copyWith(status: AuthSessionStatus.loading, message: null));
    try {
      await _sendPasswordResetEmail(email: event.email);
      emit(
        state.copyWith(
          status: AuthSessionStatus.signedOut,
          message: passwordResetSentMessage,
        ),
      );
    } catch (error) {
      emit(
        state.copyWith(
          status: AuthSessionStatus.failure,
          message: _messageFor(error),
        ),
      );
    }
  }

  /// The repository signs out an invalid session itself; the resulting
  /// session event is handled by [_onAuthUserChanged].
  Future<void> _onRevalidateRequested(
    AuthSessionRevalidateRequested event,
    Emitter<AuthSessionState> emit,
  ) async {
    if (state.user == null) return;
    try {
      await _revalidateSession();
    } catch (_) {
      // A failed check keeps the session.
    }
  }

  /// Only a sign-out that the app did not request is handled here; the
  /// bloc's own events already emit the right state for everything else.
  /// It applies whenever a user is held, whatever the status, so a session
  /// ending during another request is not missed.
  void _onAuthUserChanged(
    _AuthUserChanged event,
    Emitter<AuthSessionState> emit,
  ) {
    if (event.user == null && _ownActions == 0 && state.user != null) {
      final deleted = _repository.lastSessionEndWasAccountDeletion;
      emit(
        AuthSessionState(
          status: AuthSessionStatus.signedOut,
          hasSeenWelcome: _repository.hasSeenWelcome,
          message: deleted ? accountDeletedMessage : sessionEndedMessage,
          signOutReason: deleted
              ? AuthSignOutReason.accountDeleted
              : AuthSignOutReason.sessionEnded,
        ),
      );
    } else if (event.user != null &&
        state.user != null &&
        event.user!.id == state.user!.id) {
      // The same account with new details, such as a changed name.
      emit(state.copyWith(user: event.user, message: state.message));
    }
  }

  @override
  Future<void> close() {
    _userSub?.cancel();
    return super.close();
  }
}
