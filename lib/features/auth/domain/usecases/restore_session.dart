import '../repositories/auth_repository.dart';

/// Restores the saved session (and the welcome flag) when the app starts.
class RestoreSession {
  const RestoreSession(this._repository);

  final AuthRepository _repository;

  Future<void> call() => _repository.initialize();
}
