import '../repositories/auth_repository.dart';

/// Checks with the server whether the signed-in account's email still needs
/// verification; returns true while it does.
class CheckEmailVerification {
  const CheckEmailVerification(this._repository);

  final AuthRepository _repository;

  Future<bool> call() => _repository.refreshEmailVerification();
}
