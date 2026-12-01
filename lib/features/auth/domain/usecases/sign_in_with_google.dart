import '../entities/auth_sign_in_result.dart';
import '../repositories/auth_repository.dart';

class SignInWithGoogle {
  const SignInWithGoogle(this._repository);

  final AuthRepository _repository;

  /// [termsAccepted] is true when the user already accepted the terms on the
  /// current screen (Sign Up); otherwise new accounts must accept them next.
  Future<AuthSignInResult> call({bool termsAccepted = false}) =>
      _repository.signInWithGoogle(termsAccepted: termsAccepted);
}
