/// Limits shared by the auth screens, the auth data layer, and
/// `firestore.rules`.
abstract final class AuthLimits {
  /// Longest profile name, in Dart `String.length` units (UTF-16 code
  /// units). Matches `fullName.size() <= 100` in `firestore.rules`; a UTF-16
  /// count is never smaller than a character count, so names within this
  /// limit also pass the rule.
  static const maxNameLength = 100;
}
