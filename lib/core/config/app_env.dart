/// Supabase connection settings supplied at build time.
///
/// Values come from `--dart-define-from-file`. An empty value is a bad build
/// configuration, so it throws instead of becoming an ordinary failure.
final class AppEnv {
  const AppEnv({
    required this.supabaseUrl,
    required this.supabasePublishableKey,
  });

  /// Reads `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY`.
  ///
  /// The `fromEnvironment` calls stay `const` so the tool inlines the defines.
  factory AppEnv.fromDefines() {
    return AppEnv.fromValues(
      supabaseUrl: const String.fromEnvironment('SUPABASE_URL'),
      supabasePublishableKey: const String.fromEnvironment(
        'SUPABASE_PUBLISHABLE_KEY',
      ),
    );
  }

  /// Throws [ArgumentError] when either value is empty after trimming.
  factory AppEnv.fromValues({
    required String supabaseUrl,
    required String supabasePublishableKey,
  }) {
    final url = supabaseUrl.trim();
    final key = supabasePublishableKey.trim();
    final missing = <String>[
      if (url.isEmpty) 'SUPABASE_URL',
      if (key.isEmpty) 'SUPABASE_PUBLISHABLE_KEY',
    ];
    if (missing.isNotEmpty) {
      throw ArgumentError(
        '${missing.join(' and ')} must be set with --dart-define-from-file.',
      );
    }
    return AppEnv(supabaseUrl: url, supabasePublishableKey: key);
  }

  final String supabaseUrl;
  final String supabasePublishableKey;
}
