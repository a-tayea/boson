import 'package:shared_preferences/shared_preferences.dart';

/// Guest-cart key. The cache allow-list contains only this key.
const guestCartStorageKey = 'boson.guest_cart';

/// Plugin boundary for the guest-cart JSON string.
///
/// [getString] is synchronous after the cache has been created. Writes and
/// [reloadCache] talk to the platform.
abstract interface class GuestCartPreferences {
  /// The stored JSON, or null when the key is absent.
  String? getString(String key);

  /// Writes [value] for [key].
  Future<void> setString(String key, String value);

  /// Removes [key].
  Future<void> remove(String key);

  /// Reloads the in-memory cache from platform storage.
  Future<void> reloadCache();
}

/// [GuestCartPreferences] backed by [SharedPreferencesWithCache].
///
/// The cache updates before the platform write returns. A failed write can
/// leave [getString] ahead of disk until [reloadCache] runs.
final class SharedPreferencesGuestCartStore implements GuestCartPreferences {
  /// Wraps the cache created during bootstrap.
  const SharedPreferencesGuestCartStore(this._cache);

  final SharedPreferencesWithCache _cache;

  @override
  String? getString(String key) => _cache.getString(key);

  @override
  Future<void> setString(String key, String value) {
    return _cache.setString(key, value);
  }

  @override
  Future<void> remove(String key) => _cache.remove(key);

  @override
  Future<void> reloadCache() => _cache.reloadCache();
}
