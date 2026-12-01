import '../entities/auth_user.dart';
import '../repositories/auth_repository.dart';

/// Completes a pending registration once the user accepts the terms.
class AcceptTerms {
  const AcceptTerms(this._repository);

  final AuthRepository _repository;

  Future<AuthUser> call() => _repository.acceptTerms();
}

/// Cancels a pending registration when the user declines the terms.
class DeclineTerms {
  const DeclineTerms(this._repository);

  final AuthRepository _repository;

  Future<void> call() => _repository.declineTerms();
}
