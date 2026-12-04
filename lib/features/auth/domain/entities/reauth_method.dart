/// How the signed-in user confirms their identity again before a sensitive
/// action such as deleting the account.
enum ReauthMethod {
  /// Enter the account password.
  password,

  /// Choose the Google account again.
  google,
}
