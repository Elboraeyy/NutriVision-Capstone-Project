import '../../domain/entities/auth_user.dart';

/// Provider-neutral snapshot of a signed-in account (from Firebase `User`).
class AuthAccountModel {
  const AuthAccountModel({
    required this.uid,
    this.displayName,
    this.email,
    this.photoUrl,
  });

  final String uid;
  final String? displayName;
  final String? email;
  final String? photoUrl;

  AuthAccountModel copyWith({String? displayName}) => AuthAccountModel(
    uid: uid,
    displayName: displayName ?? this.displayName,
    email: email,
    photoUrl: photoUrl,
  );

  AuthUser toDomain() {
    final mail = email?.trim() ?? '';
    final name = displayName?.trim() ?? '';
    return AuthUser(
      id: uid,
      name: name.isNotEmpty ? name : nameFromEmail(mail),
      email: mail,
      photoUrl: photoUrl,
    );
  }

  /// `maya.lee@example.com` → `Maya Lee`, used when the provider has no
  /// display name.
  static String nameFromEmail(String email) {
    final local = email.split('@').first.trim();
    final parts = local
        .split(RegExp(r'[._-]+'))
        .where((p) => p.isNotEmpty)
        .map((p) => p[0].toUpperCase() + p.substring(1));
    final joined = parts.join(' ').trim();
    return joined.isEmpty ? 'Friend' : joined;
  }
}
