import '../repositories/auth_repository.dart';

/// Confirms the signed-in account is still valid on the server.
class RevalidateSession {
  const RevalidateSession(this._repository);

  final AuthRepository _repository;

  Future<void> call() => _repository.revalidateSession();
}
