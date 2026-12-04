/// Thrown when the Supabase build configuration is missing or invalid.
///
/// The message names the missing `--dart-define` keys but never echoes their
/// values, so it is safe to log.
class SupabaseConfigException implements Exception {
  const SupabaseConfigException(this.message);

  final String message;

  @override
  String toString() => 'SupabaseConfigException: $message';
}

/// Compile-time Supabase configuration read from `--dart-define`.
///
/// Only the public project URL and the public anon key belong here. The
/// `service_role` key must never be shipped in the Flutter client.
///
/// ```text
/// flutter run \
///   --dart-define=SUPABASE_URL=https://<project-ref>.supabase.co \
///   --dart-define=SUPABASE_ANON_KEY=<public-anon-key>
/// ```
class SupabaseConfig {
  const SupabaseConfig({required this.url, required this.anonKey});

  /// Reads `SUPABASE_URL` and `SUPABASE_ANON_KEY` from the build environment.
  factory SupabaseConfig.fromEnvironment() => const SupabaseConfig(
    url: String.fromEnvironment(urlKey),
    anonKey: String.fromEnvironment(anonKeyKey),
  );

  static const urlKey = 'SUPABASE_URL';
  static const anonKeyKey = 'SUPABASE_ANON_KEY';

  final String url;
  final String anonKey;

  /// Returns this configuration when it is usable, otherwise throws a
  /// [SupabaseConfigException] describing what to pass to `flutter run`.
  SupabaseConfig validated() {
    final missing = [
      if (url.trim().isEmpty) urlKey,
      if (anonKey.trim().isEmpty) anonKeyKey,
    ];
    if (missing.isNotEmpty) {
      throw SupabaseConfigException(
        'Missing ${missing.join(' and ')}. Run the app with '
        '--dart-define=$urlKey=<project-url> '
        '--dart-define=$anonKeyKey=<public-anon-key>.',
      );
    }
    final uri = Uri.tryParse(url.trim());
    final isLocalHost =
        uri != null && (uri.host == 'localhost' || uri.host == '127.0.0.1');
    final validScheme =
        uri != null &&
        (uri.scheme == 'https' || (uri.scheme == 'http' && isLocalHost));
    if (!validScheme || uri.host.isEmpty) {
      throw const SupabaseConfigException(
        '$urlKey must be an https URL such as https://<project-ref>.supabase.co '
        '(plain http is accepted only for a local Supabase instance).',
      );
    }
    return SupabaseConfig(url: url.trim(), anonKey: anonKey.trim());
  }
}
