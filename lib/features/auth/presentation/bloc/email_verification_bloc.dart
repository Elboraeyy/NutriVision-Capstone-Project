import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/auth_exception.dart';
import '../../domain/entities/auth_user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/usecases/check_email_verification.dart';
import '../../domain/usecases/send_email_verification.dart';

/// One-time result of a user action, shown by the screen as a toast.
enum EmailVerificationFeedback { sent, sendFailed, verified, stillUnverified }

class EmailVerificationState {
  const EmailVerificationState({
    this.needsVerification = false,
    this.email = '',
    this.isSending = false,
    this.isChecking = false,
    this.feedback,
    this.feedbackMessage,
    this.feedbackId = 0,
  });

  /// Whether the signed-in password account has not verified its email.
  final bool needsVerification;

  /// The signed-in account's email, shown in the card.
  final String email;
  final bool isSending;
  final bool isChecking;

  /// The latest user action's result; a new one increments [feedbackId].
  final EmailVerificationFeedback? feedback;

  /// User-safe error text for [EmailVerificationFeedback.sendFailed].
  final String? feedbackMessage;
  final int feedbackId;

  EmailVerificationState copyWith({
    bool? needsVerification,
    String? email,
    bool? isSending,
    bool? isChecking,
  }) => EmailVerificationState(
    needsVerification: needsVerification ?? this.needsVerification,
    email: email ?? this.email,
    isSending: isSending ?? this.isSending,
    isChecking: isChecking ?? this.isChecking,
    feedback: feedback,
    feedbackMessage: feedbackMessage,
    feedbackId: feedbackId,
  );

  EmailVerificationState withFeedback(
    EmailVerificationFeedback feedback, {
    String? message,
  }) => EmailVerificationState(
    needsVerification: needsVerification,
    email: email,
    isSending: isSending,
    isChecking: isChecking,
    feedback: feedback,
    feedbackMessage: message,
    feedbackId: feedbackId + 1,
  );
}

abstract class EmailVerificationEvent {
  const EmailVerificationEvent();
}

/// A screen showing the verification status opened: read the status and
/// check it quietly with the server.
class EmailVerificationStarted extends EmailVerificationEvent {
  const EmailVerificationStarted();
}

/// The user asked for the verification email again.
class EmailVerificationResendRequested extends EmailVerificationEvent {
  const EmailVerificationResendRequested();
}

/// The user says they verified the email: check it and report the result.
class EmailVerificationCheckRequested extends EmailVerificationEvent {
  const EmailVerificationCheckRequested();
}

class _EmailVerificationAccountChanged extends EmailVerificationEvent {
  const _EmailVerificationAccountChanged();
}

/// Soft email verification for password accounts: the app stays usable;
/// the status is shown with resend and check actions.
class EmailVerificationBloc
    extends Bloc<EmailVerificationEvent, EmailVerificationState> {
  EmailVerificationBloc({
    required AuthRepository repository,
    required SendEmailVerification sendEmailVerification,
    required CheckEmailVerification checkEmailVerification,
  }) : _repository = repository,
       _send = sendEmailVerification,
       _check = checkEmailVerification,
       super(const EmailVerificationState()) {
    on<EmailVerificationStarted>(_onStarted);
    on<EmailVerificationResendRequested>(_onResend);
    on<EmailVerificationCheckRequested>(_onCheck);
    on<_EmailVerificationAccountChanged>(_onAccountChanged);
    _userSub = repository.userChanges.listen((_) {
      if (!isClosed) add(const _EmailVerificationAccountChanged());
    });
  }

  final AuthRepository _repository;
  final SendEmailVerification _send;
  final CheckEmailVerification _check;
  StreamSubscription<AuthUser?>? _userSub;

  EmailVerificationState _current() => state.copyWith(
    needsVerification: _repository.emailNeedsVerification,
    email: _repository.currentUser?.email ?? '',
  );

  void _onAccountChanged(
    _EmailVerificationAccountChanged event,
    Emitter<EmailVerificationState> emit,
  ) => emit(_current().copyWith(isSending: false, isChecking: false));

  Future<void> _onStarted(
    EmailVerificationStarted event,
    Emitter<EmailVerificationState> emit,
  ) async {
    emit(_current());
    if (!state.needsVerification) return;
    final needs = await _check();
    emit(state.copyWith(needsVerification: needs));
  }

  Future<void> _onResend(
    EmailVerificationResendRequested event,
    Emitter<EmailVerificationState> emit,
  ) async {
    if (state.isSending) return;
    emit(state.copyWith(isSending: true));
    try {
      await _send();
      emit(
        state
            .copyWith(isSending: false)
            .withFeedback(EmailVerificationFeedback.sent),
      );
    } on AuthException catch (error) {
      emit(
        state
            .copyWith(isSending: false)
            .withFeedback(
              EmailVerificationFeedback.sendFailed,
              message: error.message,
            ),
      );
    }
  }

  Future<void> _onCheck(
    EmailVerificationCheckRequested event,
    Emitter<EmailVerificationState> emit,
  ) async {
    if (state.isChecking) return;
    emit(state.copyWith(isChecking: true));
    final needs = await _check();
    emit(
      state
          .copyWith(needsVerification: needs, isChecking: false)
          .withFeedback(
            needs
                ? EmailVerificationFeedback.stillUnverified
                : EmailVerificationFeedback.verified,
          ),
    );
  }

  @override
  Future<void> close() {
    _userSub?.cancel();
    return super.close();
  }
}
