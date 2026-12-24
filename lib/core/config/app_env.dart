import 'package:flutter/foundation.dart';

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
  /// Release builds require an `https` URL. Debug and tests may use local HTTP.
  factory AppEnv.fromDefines() {
    return AppEnv.fromValues(
      supabaseUrl: const String.fromEnvironment('SUPABASE_URL'),
      supabasePublishableKey: const String.fromEnvironment(
        'SUPABASE_PUBLISHABLE_KEY',
      ),
      requireHttps: kReleaseMode,
    );
  }

  /// Throws [ArgumentError] when either value is empty after trimming.
  ///
  /// When [requireHttps] is true, [supabaseUrl] must be an `https` URL with a
  /// host. The error names `SUPABASE_URL` and does not echo the URL or key.
  factory AppEnv.fromValues({
    required String supabaseUrl,
    required String supabasePublishableKey,
    bool requireHttps = false,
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
    if (requireHttps) {
      _requireHttpsUrl(url);
    }
    return AppEnv(supabaseUrl: url, supabasePublishableKey: key);
  }

  final String supabaseUrl;
  final String supabasePublishableKey;
}

/// Rejects a release URL that is not `https` with a host.
///
/// [url] is already trimmed and non-empty. The thrown message does not include
/// [url], so a bad define cannot leak into logs through this error.
void _requireHttpsUrl(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
    throw ArgumentError('SUPABASE_URL must be an https URL with a host.');
  }
}
