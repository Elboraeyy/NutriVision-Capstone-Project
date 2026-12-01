import '../repositories/auth_repository.dart';

/// Records that this device has shown the welcome screen.
class MarkWelcomeSeen {
  const MarkWelcomeSeen(this._repository);

  final AuthRepository _repository;

  Future<void> call() => _repository.markWelcomeSeen();
}
