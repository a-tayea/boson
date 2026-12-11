import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

/// PKCE verifier attempts for password recovery.
///
/// GoTrue keeps one verifier. [getItem] and [removeItem] do not say which
/// exchange they belong to, and [GoTrueClient.exchangeCodeForSession] can
/// still finish after a newer verifier is stored. This store numbers each
/// write, refuses to delete a newer verifier, and remembers which attempt
/// produced a recovery [Session] until the session bloc accepts or rejects it.
/// Verifier reads and writes run one at a time, so a write cannot change the
/// attempt after a value has already been read.
///
/// The association is the [Session] instance, not the user id. Two recoveries
/// for the same account are different sessions.
final class RecoveryAttemptStore extends GotrueAsyncStorage {
  /// Wraps the storage GoTrue uses for the code verifier.
  RecoveryAttemptStore(this._inner);

  /// Key GoTrue 2.27.3 reads in `exchangeCodeForSession`.
  ///
  /// That key is `Constants.defaultStorageKey` (`supabase.auth.token`) plus
  /// `-code-verifier`. The constant is not exported, so the literal is pinned
  /// to this client version.
  static const verifierKey = 'supabase.auth.token-code-verifier';

  final GotrueAsyncStorage _inner;

  var _issued = 0;
  var _storedAttempt = 0;
  var _signOutFence = 0;
  int? _readAttempt;
  final List<_BoundRecovery> _bindings = [];
  Future<void> _storageTail = Future<void>.value();

  /// Highest attempt already stored. Zero means no reset has been stored.
  int get issuedAttempt => _issued;

  /// Marks every attempt already stored as covered by the sign-out that is
  /// about to delete the verifier. A write that happens afterward stays.
  int captureSignOutFence() {
    if (_issued > _signOutFence) {
      _signOutFence = _issued;
    }
    return _signOutFence;
  }

  /// Associates [session] with the verifier read that is still in flight.
  ///
  /// Call this after `getSessionFromUrl` returns and before another exchange
  /// may read the verifier. The public auth stream delivers the matching
  /// event later, on a separate turn.
  void bindRecoverySession(Session session) {
    final attempt = _readAttempt;
    if (attempt == null) {
      return;
    }
    _bindings.add(
      _BoundRecovery(
        session: session,
        attempt: attempt,
        isLatestAttempt: _issued == attempt,
      ),
    );
  }

  /// The attempt bound to this [session] instance, without removing it.
  ///
  /// A different instance, including another recovery for the same user, does
  /// not match. The binding stays until [discardRecovery], so the bloc can
  /// still see which session to sign out if it rejects the recovery.
  RecoveryAttemptStamp? stampFor(Session session) {
    final binding = _bindingForSession(session);
    if (binding == null) {
      return null;
    }
    return RecoveryAttemptStamp(
      attempt: binding.attempt,
      isLatestAttempt: binding.isLatestAttempt,
    );
  }

  /// The recovery session for [attempt], or null when it was never bound
  /// or has already been discarded.
  Session? sessionFor(int attempt) {
    for (final binding in _bindings) {
      if (binding.attempt == attempt) {
        return binding.session;
      }
    }
    return null;
  }

  /// Drops the retained recovery session for [attempt].
  ///
  /// This does not sign out. Call it when the recovery is accepted, or after
  /// the identity check has decided whether GoTrue's current session is this
  /// one.
  void discardRecovery(int attempt) {
    _bindings.removeWhere((binding) => binding.attempt == attempt);
  }

  _BoundRecovery? _bindingForSession(Session session) {
    for (final binding in _bindings) {
      if (identical(binding.session, session)) {
        return binding;
      }
    }
    return null;
  }

  /// Drops the in-flight read once the exchange that made it has returned.
  ///
  /// The bound session keeps its own copy of the attempt.
  void endExchange() {
    _readAttempt = null;
  }

  @override
  Future<String?> getItem({required String key}) {
    if (key != verifierKey) {
      return _inner.getItem(key: key);
    }
    // Held across the storage read so a newer write cannot change the
    // attempt after this value was already read.
    return _serialized(() async {
      final value = await _inner.getItem(key: key);
      if (value != null) {
        _readAttempt = _storedAttempt;
      }
      return value;
    });
  }

  @override
  Future<void> setItem({required String key, required String value}) {
    if (key != verifierKey) {
      return _inner.setItem(key: key, value: value);
    }
    return _serialized(() async {
      await _inner.setItem(key: key, value: value);
      _issued += 1;
      _storedAttempt = _issued;
    });
  }

  @override
  Future<void> removeItem({required String key}) {
    if (key != verifierKey) {
      return _inner.removeItem(key: key);
    }
    return _serialized(() async {
      final stored = _storedAttempt;
      final coveredBySignOut = stored != 0 && stored <= _signOutFence;
      final readThisExchange = _readAttempt != null && stored == _readAttempt;
      if (stored != 0 && !coveredBySignOut && !readThisExchange) {
        return;
      }
      await _inner.removeItem(key: key);
      _storedAttempt = 0;
    });
  }

  /// One verifier operation at a time. A failed operation does not stall
  /// the next one, and the token request itself is not held here.
  Future<T> _serialized<T>(Future<T> Function() action) {
    final previous = _storageTail;
    final done = Completer<void>();
    _storageTail = done.future;
    final result = previous
        .then<void>((_) {}, onError: (Object _, StackTrace _) {})
        .then((_) => action());
    result.whenComplete(done.complete);
    return result;
  }
}

/// The attempt that created one recovery session.
final class RecoveryAttemptStamp {
  /// Creates a stamp captured when the exchange returned.
  const RecoveryAttemptStamp({
    required this.attempt,
    required this.isLatestAttempt,
  });

  /// Verifier write that this exchange read.
  final int attempt;

  /// True when no newer verifier was stored before the exchange returned.
  final bool isLatestAttempt;
}

final class _BoundRecovery {
  const _BoundRecovery({
    required this.session,
    required this.attempt,
    required this.isLatestAttempt,
  });

  final Session session;
  final int attempt;
  final bool isLatestAttempt;
}
