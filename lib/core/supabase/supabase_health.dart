import 'dart:async';
import 'dart:io';

import '../error/failure.dart';
import '../error/failure_mapper.dart';
import '../error/result.dart';
import '../logging/app_logger.dart';

/// Reads the Auth health status code for [uri] using [apiKey].
///
/// The key is the `apikey` header, which is the header the Supabase client
/// sends. Redirects stay off so that key is not forwarded to another host.
typedef SupabaseHealthRequest = Future<int> Function(Uri uri, String apiKey);

const _healthTimeout = Duration(seconds: 5);

/// `GET {SUPABASE_URL}/auth/v1/health`.
///
/// GoTrue serves health at this path on the local API.
Uri supabaseAuthHealthUri(String supabaseUrl) {
  final base = Uri.parse(supabaseUrl);
  final prefix = base.path.endsWith('/') ? base.path : '${base.path}/';
  return base.replace(path: '${prefix}auth/v1/health');
}

/// One Auth health check. The page receives [check] and does not build a client.
final class SupabaseHealthCheck {
  /// [request] is the HTTP boundary. Tests pass a fake status or error.
  SupabaseHealthCheck({
    required this._healthUri,
    required this._publishableKey,
    required this._request,
    AppLogger? logger,
  }) : _logger = logger ?? AppLogger();

  factory SupabaseHealthCheck.dartIo({
    required String supabaseUrl,
    required String publishableKey,
    AppLogger? logger,
  }) {
    return SupabaseHealthCheck(
      healthUri: supabaseAuthHealthUri(supabaseUrl),
      publishableKey: publishableKey,
      request: _readStatusCode,
      logger: logger,
    );
  }

  final Uri _healthUri;
  final String _publishableKey;
  final SupabaseHealthRequest _request;
  final AppLogger _logger;

  Future<Result<void>> check() async {
    try {
      final statusCode = await _request(_healthUri, _publishableKey);
      return _finish(mapSupabaseHealthStatus(statusCode));
    } on Object catch (error) {
      // Programming errors propagate. Transport errors become a Failure.
      return _finish(Err(mapException(error)));
    }
  }

  Result<void> _finish(Result<void> result) {
    if (result case Err(:final failure)) {
      _logger.log(AppLogger.supabaseHealthFailed, {
        AppLogger.failureKind: failure.runtimeType.toString(),
      });
    }
    return result;
  }
}

/// Maps an Auth health status. Only 200 is success.
///
/// HTTP 5xx is [ServerFailure], matching the data-layer rule. Any other
/// status has no mapped meaning and is [UnexpectedFailure].
Result<void> mapSupabaseHealthStatus(int statusCode) {
  if (statusCode == 200) {
    return const Ok(null);
  }
  if (statusCode >= 500 && statusCode <= 599) {
    return const Err(ServerFailure());
  }
  return const Err(UnexpectedFailure());
}

Future<int> _readStatusCode(Uri uri, String apiKey) async {
  final client = HttpClient();
  final pending = _send(client, uri, apiKey);
  try {
    return await pending.timeout(_healthTimeout);
  } finally {
    client.close(force: true);
    // A timeout closes the client, and the original request then fails too.
    // That second error is the same timeout already returned above.
    unawaited(pending.then<void>((_) {}, onError: (Object _) {}));
  }
}

Future<int> _send(HttpClient client, Uri uri, String apiKey) async {
  final request = await client.getUrl(uri);
  request.followRedirects = false;
  request.headers.set('apikey', apiKey);
  final response = await request.close();
  await response.drain<void>();
  return response.statusCode;
}
