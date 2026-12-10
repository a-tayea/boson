import 'dart:async';

import 'package:boson/features/auth/data/recovery_attempt_store.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Exchanges auth deep links one at a time.
///
/// Supabase's own listener is left off. On Android, `app_links` 7.2.2 puts
/// the cold-start link on [links] when this listens, and a later link arrives
/// on the same stream. This does not also read the initial-link method, so
/// each of those deliveries is exchanged once.
///
/// `onAuthStateChange` is an asynchronous stream. Returning from
/// [exchangeUrl] resumes this function before that listener runs, so the
/// recovery attempt is bound to the returned [Session] before the lock is
/// released.
final class AuthLinkExchange {
  /// [exchangeUrl] is `GoTrueClient.getSessionFromUrl`.
  AuthLinkExchange({
    required this.links,
    required this.exchangeUrl,
    required this.attempts,
  });

  final Stream<Uri> links;
  final Future<AuthSessionUrlResponse> Function(Uri uri) exchangeUrl;
  final RecoveryAttemptStore attempts;
  final _AsyncLock _lock = _AsyncLock();
  StreamSubscription<Uri>? _subscription;

  /// Starts listening. A second call does nothing.
  void start() {
    if (_subscription != null) {
      return;
    }
    _subscription = links.listen((uri) {
      if (!_isAuthCallback(uri)) {
        return;
      }
      unawaited(_exchange(uri));
    });
  }

  /// Cancels the link subscription.
  Future<void> close() async {
    final subscription = _subscription;
    _subscription = null;
    await subscription?.cancel();
  }

  Future<void> _exchange(Uri uri) {
    return _lock.run(() async {
      try {
        final response = await exchangeUrl(uri);
        if (response.redirectType == AuthChangeEvent.passwordRecovery.name) {
          attempts.bindRecoverySession(response.session);
        }
      } on AuthException {
        // The code was rejected or already used. No session was saved.
        return;
      } finally {
        attempts.endExchange();
      }
    });
  }
}

/// Same parameters `supabase_flutter` 2.18.3 treats as an auth callback.
bool _isAuthCallback(Uri uri) {
  final fragmentParameters = Uri.splitQueryString(uri.fragment);
  bool hasParameter(String key) {
    return uri.queryParameters.containsKey(key) ||
        fragmentParameters.containsKey(key);
  }

  return hasParameter('access_token') ||
      hasParameter('code') ||
      hasParameter('error') ||
      hasParameter('error_code') ||
      hasParameter('error_description');
}

/// Runs actions one after another. A failure does not block the next action.
final class _AsyncLock {
  Future<void> _tail = Future<void>.value();

  Future<T> run<T>(Future<T> Function() action) {
    final previous = _tail;
    final done = Completer<void>();
    _tail = done.future;
    final result = previous
        .then<void>((_) {}, onError: (Object _, StackTrace _) {})
        .then((_) => action());
    result.whenComplete(done.complete);
    return result;
  }
}
