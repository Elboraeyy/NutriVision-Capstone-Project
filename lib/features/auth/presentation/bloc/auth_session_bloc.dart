import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/auth_user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/usecases/sign_in.dart';
import '../../domain/usecases/sign_out.dart';
import '../../domain/usecases/sign_up.dart';

enum AuthSessionStatus { signedOut, loading, signedIn, failure }

class AuthSessionState {
  const AuthSessionState({
    this.status = AuthSessionStatus.signedOut,
    this.user,
    this.hasSeenWelcome = false,
    this.message,
  });

  final AuthSessionStatus status;
  final AuthUser? user;
  final bool hasSeenWelcome;
  final String? message;

  AuthSessionState copyWith({
    AuthSessionStatus? status,
    AuthUser? user,
    bool? hasSeenWelcome,
    String? message,
    bool clearUser = false,
  }) {
    return AuthSessionState(
      status: status ?? this.status,
      user: clearUser ? null : user ?? this.user,
      hasSeenWelcome: hasSeenWelcome ?? this.hasSeenWelcome,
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

class PasswordResetRequested extends AuthSessionEvent {
  const PasswordResetRequested({
    required this.email,
    required this.newPassword,
  });

  final String email;
  final String newPassword;
}

class AuthSessionBloc extends Bloc<AuthSessionEvent, AuthSessionState> {
  AuthSessionBloc({
    required AuthRepository repository,
    required SignIn signIn,
    required SignUp signUp,
    required SignOut signOut,
  }) : _repository = repository,
       _signIn = signIn,
       _signUp = signUp,
       _signOut = signOut,
       super(
         AuthSessionState(
           user: repository.currentUser,
           hasSeenWelcome: repository.hasSeenWelcome,
         ),
       ) {
    on<AuthSessionRestoreRequested>(_onAuthSessionRestoreRequested);
    on<SignInRequested>(_onSignInRequested);
    on<SignUpRequested>(_onSignUpRequested);
    on<SignOutRequested>(_onSignOutRequested);
    on<WelcomeSeenMarked>(_onWelcomeSeenMarked);
    on<PasswordResetRequested>(_onPasswordResetRequested);
  }

  final SignIn _signIn;
  final SignUp _signUp;
  final SignOut _signOut;
  final AuthRepository _repository;

  Future<void> _onAuthSessionRestoreRequested(
    AuthSessionRestoreRequested event,
    Emitter<AuthSessionState> emit,
  ) async {
    emit(state.copyWith(status: AuthSessionStatus.loading, message: null));
    try {
      await _repository.initialize();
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
    emit(state.copyWith(status: AuthSessionStatus.loading, message: null));
    try {
      final user = await _signIn(email: event.email, password: event.password);
      emit(
        state.copyWith(
          status: AuthSessionStatus.signedIn,
          user: user,
          hasSeenWelcome: true,
          message: null,
        ),
      );
    } catch (error) {
      final cleanMessage = error.toString().replaceFirst('Exception: ', '');
      emit(
        state.copyWith(
          status: AuthSessionStatus.failure,
          message: cleanMessage,
        ),
      );
    }
  }

  Future<void> _onSignUpRequested(
    SignUpRequested event,
    Emitter<AuthSessionState> emit,
  ) async {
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
          message: null,
        ),
      );
    } catch (error) {
      final cleanMessage = error.toString().replaceFirst('Exception: ', '');
      emit(
        state.copyWith(
          status: AuthSessionStatus.failure,
          message: cleanMessage,
        ),
      );
    }
  }

  Future<void> _onSignOutRequested(
    SignOutRequested event,
    Emitter<AuthSessionState> emit,
  ) async {
    await _signOut();
    emit(
      AuthSessionState(
        status: AuthSessionStatus.signedOut,
        hasSeenWelcome: _repository.hasSeenWelcome,
      ),
    );
  }

  Future<void> _onWelcomeSeenMarked(
    WelcomeSeenMarked event,
    Emitter<AuthSessionState> emit,
  ) async {
    await _repository.markWelcomeSeen();
    emit(state.copyWith(hasSeenWelcome: true));
  }

  Future<void> _onPasswordResetRequested(
    PasswordResetRequested event,
    Emitter<AuthSessionState> emit,
  ) async {
    emit(state.copyWith(status: AuthSessionStatus.loading, message: null));
    try {
      await _repository.resetPassword(
        email: event.email,
        newPassword: event.newPassword,
      );
      emit(
        state.copyWith(
          status: AuthSessionStatus.signedOut,
          message:
              'Password updated successfully. Sign in with your new password.',
        ),
      );
    } catch (error) {
      final cleanMessage = error.toString().replaceFirst('Exception: ', '');
      emit(
        state.copyWith(
          status: AuthSessionStatus.failure,
          message: cleanMessage,
        ),
      );
    }
  }
}
