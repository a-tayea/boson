import 'dart:async';

import 'package:boson/features/cart/data/datasources/guest_cart_local_data_source.dart';
import 'package:boson/features/cart/data/datasources/guest_cart_preferences.dart';
import 'package:boson/features/cart/domain/entities/guest_cart_item.dart';
import 'package:flutter_test/flutter_test.dart';

const _variantId = 'a3000000-0000-4000-8000-000000000001';
const _secondVariantId = 'a3000000-0000-4000-8000-000000000002';

const _first = GuestCartItem(variantId: _variantId, qty: 2);
const _second = GuestCartItem(variantId: _secondVariantId, qty: 1);
const _updated = GuestCartItem(variantId: _variantId, qty: 4);

void main() {
  late _FakeGuestCartPreferences preferences;
  late GuestCartLocalDataSource source;

  setUp(() {
    preferences = _FakeGuestCartPreferences();
    source = GuestCartLocalDataSource(preferences);
  });

  test('restores a previously persisted cart on the first read', () async {
    preferences.seed(
      '[{"variant_id":"$_variantId","qty":2},'
      '{"variant_id":"$_secondVariantId","qty":1}]',
    );
    source = GuestCartLocalDataSource(preferences);

    expect(await source.readGuestCart(), [_first, _second]);
  });

  test('restores an empty cart when storage is missing', () async {
    expect(await source.readGuestCart(), isEmpty);
  });

  test('persists then reads the same items', () async {
    await source.writeGuestCart(const [_first, _second]);

    expect(await source.readGuestCart(), [_first, _second]);
    expect(
      preferences.disk[guestCartStorageKey],
      '[{"variant_id":"$_variantId","qty":2},'
      '{"variant_id":"$_secondVariantId","qty":1}]',
    );
  });

  test('clear empties storage', () async {
    await source.writeGuestCart(const [_first]);
    await source.clearGuestCart();

    expect(await source.readGuestCart(), isEmpty);
    expect(preferences.disk.containsKey(guestCartStorageKey), isFalse);
  });

  test('corrupt JSON does not throw and reads as an empty cart', () async {
    preferences.seed('{');
    source = GuestCartLocalDataSource(preferences);

    expect(await source.readGuestCart(), isEmpty);
    await source.flushGuestWrites();
    expect(preferences.disk[guestCartStorageKey], '[]');
  });

  test('keeps usable items when one stored element is bad', () async {
    preferences.seed(
      '[{"variant_id":"$_variantId","qty":2},'
      '{"variant_id":"bad","qty":1}]',
    );
    source = GuestCartLocalDataSource(preferences);

    expect(await source.readGuestCart(), [_first]);
    await source.flushGuestWrites();
    expect(
      preferences.disk[guestCartStorageKey],
      '[{"variant_id":"$_variantId","qty":2}]',
    );
  });

  test(
    'two writes complete in call order and the last snapshot wins',
    () async {
      preferences.pauseNextWrite();
      final firstWrite = source.writeGuestCart(const [_first]);
      final secondWrite = source.writeGuestCart(const [_first, _second]);

      await Future<void>.delayed(Duration.zero);
      expect(preferences.startedWrites, 1);

      preferences.resumeWrite();
      await firstWrite;
      await secondWrite;

      expect(preferences.completedWrites, [
        '[{"variant_id":"$_variantId","qty":2}]',
        '[{"variant_id":"$_variantId","qty":2},'
            '{"variant_id":"$_secondVariantId","qty":1}]',
      ]);
      expect(await source.readGuestCart(), [_first, _second]);
    },
  );

  test('flush waits for an in-flight write and a queued write', () async {
    preferences.pauseNextWrite();
    final firstWrite = source.writeGuestCart(const [_first]);
    final secondWrite = source.writeGuestCart(const [_updated]);
    var flushed = false;
    final flush = source.flushGuestWrites().then((_) {
      flushed = true;
    });

    await Future<void>.delayed(Duration.zero);
    expect(flushed, isFalse);

    preferences.resumeWrite();
    await firstWrite;
    await secondWrite;
    await flush;

    expect(flushed, isTrue);
    expect(await source.readGuestCart(), [_updated]);
  });

  test('a failed write is reported and a later write still succeeds', () async {
    await source.writeGuestCart(const [_first]);
    preferences.failNextWrite();

    await expectLater(
      source.writeGuestCart(const [_updated]),
      throwsA(isA<StateError>()),
    );
    expect(await source.readGuestCart(), [_first]);

    await source.writeGuestCart(const [_second]);

    expect(await source.readGuestCart(), [_second]);
    expect(
      preferences.disk[guestCartStorageKey],
      '[{"variant_id":"$_secondVariantId","qty":1}]',
    );
  });

  test('retry after a failed write stores the latest snapshot', () async {
    await source.writeGuestCart(const [_first]);
    preferences.failNextWrite();

    await expectLater(
      source.writeGuestCart(const [_updated]),
      throwsA(isA<StateError>()),
    );

    await source.writeGuestCart(const [_updated]);
    await source.flushGuestWrites();

    expect(await source.readGuestCart(), [_updated]);
    expect(
      preferences.disk[guestCartStorageKey],
      '[{"variant_id":"$_variantId","qty":4}]',
    );
  });

  test('flush fails after a failed latest write', () async {
    preferences.failNextWrite();
    await expectLater(
      source.writeGuestCart(const [_first]),
      throwsA(isA<StateError>()),
    );

    await expectLater(source.flushGuestWrites(), throwsA(isA<StateError>()));
  });

  test('flush succeeds after a later successful write', () async {
    preferences.failNextWrite();
    await expectLater(
      source.writeGuestCart(const [_first]),
      throwsA(isA<StateError>()),
    );

    await source.writeGuestCart(const [_second]);
    await source.flushGuestWrites();

    expect(await source.readGuestCart(), [_second]);
  });

  test('flush succeeds after a successful retry', () async {
    preferences.failNextWrite();
    await expectLater(
      source.writeGuestCart(const [_first]),
      throwsA(isA<StateError>()),
    );

    await source.writeGuestCart(const [_first]);
    await source.flushGuestWrites();

    expect(await source.readGuestCart(), [_first]);
  });

  test('a failed write does not become the next read', () async {
    await source.writeGuestCart(const [_first]);
    preferences.failNextWrite();

    await expectLater(
      source.writeGuestCart(const [_updated]),
      throwsA(isA<StateError>()),
    );

    expect(await source.readGuestCart(), [_first]);
    expect(
      preferences.disk[guestCartStorageKey],
      '[{"variant_id":"$_variantId","qty":2}]',
    );
  });

  test(
    'a write before the first read still restores the previous cart',
    () async {
      preferences.seed('[{"variant_id":"$_variantId","qty":2}]');
      source = GuestCartLocalDataSource(preferences);
      preferences.failNextWrite();

      await expectLater(
        source.writeGuestCart(const [_updated]),
        throwsA(isA<StateError>()),
      );

      expect(await source.readGuestCart(), [_first]);
    },
  );
}

final class _FakeGuestCartPreferences implements GuestCartPreferences {
  final Map<String, String> disk = {};
  final Map<String, String> cache = {};
  final List<String> completedWrites = [];
  int startedWrites = 0;
  Completer<void>? _pause;
  var _failNextWrite = false;

  void seed(String value) {
    disk[guestCartStorageKey] = value;
    cache[guestCartStorageKey] = value;
  }

  void pauseNextWrite() {
    _pause = Completer<void>();
  }

  void resumeWrite() {
    _pause?.complete();
    _pause = null;
  }

  void failNextWrite() {
    _failNextWrite = true;
  }

  @override
  String? getString(String key) => cache[key];

  @override
  Future<void> setString(String key, String value) async {
    startedWrites++;
    cache[key] = value;
    final pause = _pause;
    if (pause != null) {
      await pause.future;
    }
    if (_failNextWrite) {
      _failNextWrite = false;
      throw StateError('write failed');
    }
    disk[key] = value;
    completedWrites.add(value);
  }

  @override
  Future<void> remove(String key) async {
    cache.remove(key);
    if (_failNextWrite) {
      _failNextWrite = false;
      throw StateError('write failed');
    }
    disk.remove(key);
  }

  @override
  Future<void> reloadCache() async {
    cache
      ..clear()
      ..addAll(disk);
  }
}
