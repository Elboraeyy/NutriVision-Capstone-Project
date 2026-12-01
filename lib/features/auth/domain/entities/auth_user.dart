class AuthUser {
  const AuthUser({
    required this.id,
    required this.name,
    required this.email,
    this.photoUrl,
  });

  /// Stable account id (the Firebase UID in production).
  final String id;
  final String name;
  final String email;

  /// Profile photo from the sign-in provider (for example Google), if any.
  final String? photoUrl;
}
