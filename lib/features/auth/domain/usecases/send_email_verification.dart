import '../repositories/auth_repository.dart';

/// Sends the signed-in account a link to verify its email (again).
class SendEmailVerification {
  const SendEmailVerification(this._repository);

  final AuthRepository _repository;

  Future<void> call() => _repository.sendEmailVerification();
}
