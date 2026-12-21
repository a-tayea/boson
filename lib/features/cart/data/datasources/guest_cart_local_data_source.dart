import 'dart:async';

import 'package:boson/features/cart/data/datasources/guest_cart_preferences.dart';
import 'package:boson/features/cart/data/models/guest_cart_rows.dart';
import 'package:boson/features/cart/domain/entities/guest_cart_item.dart';

/// Local guest cart stored as `[{variant_id, qty}]` JSON.
///
/// Reads return the last persisted snapshot, not the plugin cache. The cache
/// updates before a platform write finishes, so a failed write must not
/// become the source of truth. One writer runs at a time. A failed write
/// is reported to that caller and does not stall the next write.
final class GuestCartLocalDataSource {
  /// Restores the last persisted snapshot from [_preferences] immediately.
  ///
  /// Call this only after the cache has loaded platform storage. A write
  /// may run before the first read, so restore cannot wait for that read.
  GuestCartLocalDataSource(this._preferences) {
    _restoreFromStorage();
  }

  final GuestCartPreferences _preferences;

  List<GuestCartItem> _lastPersistedSnapshot = const [];
  Object? _latestWriteError;
  StackTrace? _latestWriteStack;
  Future<void> _tail = Future<void>.value();

  /// The latest persisted items, after every pending write has settled.
  Future<List<GuestCartItem>> readGuestCart() async {
    await _tail;
    return _lastPersistedSnapshot;
  }

  /// Persists [items] as the latest intended snapshot.
  Future<void> writeGuestCart(List<GuestCartItem> items) {
    final snapshot = normalizeGuestCartItems(items);
    final encoded = encodeGuestCartPayload(snapshot);
    return _enqueue(() => _persist(encoded, snapshot));
  }

  /// Removes the stored guest cart.
  Future<void> clearGuestCart() {
    return _enqueue(_clear);
  }

  /// Waits for every pending write, including one already in flight.
  ///
  /// Throws the latest persist error when that write failed.
  Future<void> flushGuestWrites() async {
    await _tail;
    final error = _latestWriteError;
    final stack = _latestWriteStack;
    if (error != null) {
      Error.throwWithStackTrace(error, stack ?? StackTrace.current);
    }
  }

  void _restoreFromStorage() {
    final String? raw;
    try {
      raw = _preferences.getString(guestCartStorageKey);
    } on TypeError {
      _lastPersistedSnapshot = const [];
      unawaited(_ignoreWriteFailure(clearGuestCart()));
      return;
    }

    final decoded = decodeGuestCartPayload(raw);
    _lastPersistedSnapshot = decoded.items;
    if (decoded.needsRepair) {
      unawaited(_ignoreWriteFailure(writeGuestCart(decoded.items)));
    }
  }

  Future<void> _persist(String encoded, List<GuestCartItem> snapshot) async {
    try {
      await _preferences.setString(guestCartStorageKey, encoded);
      _lastPersistedSnapshot = snapshot;
      _latestWriteError = null;
      _latestWriteStack = null;
    } on Object catch (error, stack) {
      _recordWriteFailure(error, stack);
      await _reloadAfterFailure();
      Error.throwWithStackTrace(error, stack);
    }
  }

  Future<void> _clear() async {
    try {
      await _preferences.remove(guestCartStorageKey);
      _lastPersistedSnapshot = const [];
      _latestWriteError = null;
      _latestWriteStack = null;
    } on Object catch (error, stack) {
      _recordWriteFailure(error, stack);
      await _reloadAfterFailure();
      Error.throwWithStackTrace(error, stack);
    }
  }

  void _recordWriteFailure(Object error, StackTrace stack) {
    _latestWriteError = error;
    _latestWriteStack = stack;
  }

  Future<void> _reloadAfterFailure() async {
    try {
      await _preferences.reloadCache();
    } on Object {
      // Reads use [_lastPersistedSnapshot], so a reload failure cannot
      // make a failed write the returned cart. The persist error is
      // rethrown by the caller of this method.
    }
  }

  /// Repair writes started during restore have no caller. The failure is
  /// still recorded for [flushGuestWrites].
  Future<void> _ignoreWriteFailure(Future<void> write) {
    return write.then<void>((_) {}, onError: (Object _, StackTrace _) {});
  }

  /// One platform write at a time. The tail always completes, so a failed
  /// write cannot stall the next write or Retry.
  Future<void> _enqueue(Future<void> Function() action) {
    final previous = _tail;
    final gate = Completer<void>();
    _tail = gate.future;
    final result = previous.then((_) => action());
    // Listen on both paths so a failed write is not an unhandled error on
    // the tail. The caller still receives [result].
    unawaited(
      result.then<void>(
        (_) {
          gate.complete();
        },
        onError: (Object _, StackTrace _) {
          gate.complete();
        },
      ),
    );
    return result;
  }
}
