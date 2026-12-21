import 'dart:async';
import 'dart:io';

import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/cart/data/datasources/cart_remote_data_source.dart';
import 'package:boson/features/cart/data/datasources/guest_cart_local_data_source.dart';
import 'package:boson/features/cart/data/datasources/guest_cart_preferences.dart';
import 'package:boson/features/cart/data/repositories/supabase_cart_repository.dart';
import 'package:boson/features/cart/domain/entities/cart_line.dart';
import 'package:boson/features/cart/domain/entities/guest_cart_item.dart';
import 'package:boson/features/cart/domain/entities/guest_cart_merge_result.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _lineId = 'a4000000-0000-4000-8000-000000000001';
const _secondLineId = 'a4000000-0000-4000-8000-000000000002';
const _variantId = 'a3000000-0000-4000-8000-000000000001';
const _secondVariantId = 'a3000000-0000-4000-8000-000000000002';
const _productId = 'a2000000-0000-4000-8000-000000000001';

const _first = GuestCartItem(variantId: _variantId, qty: 2);
const _second = GuestCartItem(variantId: _secondVariantId, qty: 1);
const _updated = GuestCartItem(variantId: _variantId, qty: 4);
const _capped = GuestCartItem(variantId: _variantId, qty: 10);

void main() {
  late _FakeCartRemoteDataSource source;
  late _FakeGuestCartPreferences preferences;
  late GuestCartLocalDataSource guestSource;
  late SupabaseCartRepository repository;

  setUp(() {
    source = _FakeCartRemoteDataSource();
    preferences = _FakeGuestCartPreferences();
    guestSource = GuestCartLocalDataSource(preferences);
    repository = SupabaseCartRepository(source, guestSource);
  });

  group('getCart', () {
    test('returns an empty cart', () async {
      final result = await repository.getCart();

      expect(result, isA<Ok<List<CartLine>>>());
      expect((result as Ok<List<CartLine>>).value, isEmpty);
    });

    test('keeps snapshot order', () async {
      source.rows = [
        _lineRow(),
        _lineRow(
          id: _secondLineId,
          variantId: _secondVariantId,
          createdAt: '2026-06-17T17:00:01Z',
        ),
      ];

      final result = await repository.getCart();

      expect(result, isA<Ok<List<CartLine>>>());
      final lines = (result as Ok<List<CartLine>>).value;
      expect(lines.map((line) => line.variantId), [
        _variantId,
        _secondVariantId,
      ]);
    });

    test('maps insufficient stock to a stock failure', () async {
      await _expectHint(
        repository.getCart,
        hint: 'INSUFFICIENT_STOCK',
        source: source,
        failure: isA<StockFailure>(),
      );
    });

    test('maps an unavailable item to a stock failure', () async {
      await _expectHint(
        repository.getCart,
        hint: 'ITEM_UNAVAILABLE',
        source: source,
        failure: isA<StockFailure>(),
      );
    });

    test('maps an invalid quantity to a validation failure', () async {
      await _expectHint(
        repository.getCart,
        hint: 'INVALID_QUANTITY',
        source: source,
        failure: isA<ValidationFailure>(),
      );
    });

    test('maps a missing session to an auth failure', () async {
      await _expectHint(
        repository.getCart,
        hint: 'NOT_AUTHENTICATED',
        source: source,
        failure: isA<AuthFailure>(),
      );
    });

    test('maps a missing cart to a server failure', () async {
      await _expectHint(
        repository.getCart,
        hint: 'CART_MISSING',
        source: source,
        failure: isA<ServerFailure>(),
      );
    });

    test('maps a socket exception to a network failure', () async {
      source.error = const SocketException('failed');

      final result = await repository.getCart();

      expect(result, isA<Err<List<CartLine>>>());
      expect((result as Err<List<CartLine>>).failure, isA<NetworkFailure>());
    });

    test('maps a bad row to an unexpected failure', () async {
      source.rows = [_lineRow(createdAt: '2026-06-17T17:00:00')];

      final result = await repository.getCart();

      expect(result, isA<Err<List<CartLine>>>());
      expect((result as Err<List<CartLine>>).failure, isA<UnexpectedFailure>());
    });

    test('maps a malformed snapshot to an unexpected failure', () async {
      source.error = const FormatException('cart');

      final result = await repository.getCart();

      expect(result, isA<Err<List<CartLine>>>());
      expect((result as Err<List<CartLine>>).failure, isA<UnexpectedFailure>());
    });

    test('programming errors propagate', () {
      source.error = ArgumentError('bug');

      expect(repository.getCart(), throwsArgumentError);
    });
  });

  group('setQuantity', () {
    test('forwards the variant and quantity and parses the snapshot', () async {
      source.rows = [_lineRow(quantity: 4)];

      final result = await repository.setQuantity(
        variantId: _variantId,
        quantity: 4,
      );

      expect(source.variantId, _variantId);
      expect(source.quantity, 4);
      expect(source.removeCalls, 0);
      expect(result, isA<Ok<List<CartLine>>>());
      expect((result as Ok<List<CartLine>>).value.single.quantity, 4);
    });
  });

  group('removeItem', () {
    test('forwards the variant and parses the snapshot', () async {
      final result = await repository.removeItem(variantId: _variantId);

      expect(source.variantId, _variantId);
      expect(source.removeCalls, 1);
      expect(source.quantity, isNull);
      expect(result, isA<Ok<List<CartLine>>>());
      expect((result as Ok<List<CartLine>>).value, isEmpty);
    });
  });

  group('readGuestCart', () {
    test('returns persisted ids, quantities, and order', () async {
      await repository.writeGuestCart(const [_first, _second]);

      final result = await repository.readGuestCart();

      expect(result, isA<Ok<List<GuestCartItem>>>());
      expect((result as Ok<List<GuestCartItem>>).value, [_first, _second]);
    });

    test('returns stored ids without dropping unknown variants', () async {
      const unknown = GuestCartItem(
        variantId: 'a3000000-0000-4000-8000-000000000099',
        qty: 3,
      );
      await repository.writeGuestCart(const [unknown]);

      final result = await repository.readGuestCart();

      expect(result, isA<Ok<List<GuestCartItem>>>());
      expect((result as Ok<List<GuestCartItem>>).value, [unknown]);
    });

    test('waits for an in-flight write before returning', () async {
      preferences.pauseNextWrite();
      final write = repository.writeGuestCart(const [_first]);
      var readCompleted = false;
      final read = repository.readGuestCart().then((result) {
        readCompleted = true;
        return result;
      });

      await Future<void>.delayed(Duration.zero);
      expect(readCompleted, isFalse);

      preferences.resumeWrite();
      await write;
      final result = await read;

      expect(readCompleted, isTrue);
      expect(result, isA<Ok<List<GuestCartItem>>>());
      expect((result as Ok<List<GuestCartItem>>).value, [_first]);
    });

    test('returns the previous snapshot after a failed write', () async {
      await repository.writeGuestCart(const [_first]);
      preferences.failNextWrite();

      final failed = await repository.writeGuestCart(const [_updated]);
      final result = await repository.readGuestCart();

      expect(failed, isA<Err<void>>());
      expect(result, isA<Ok<List<GuestCartItem>>>());
      expect((result as Ok<List<GuestCartItem>>).value, [_first]);
    });
  });

  group('writeGuestCart', () {
    test('persists quantity 10', () async {
      final result = await repository.writeGuestCart(const [_capped]);

      expect(result, isA<Ok<void>>());
      expect(
        (await repository.readGuestCart() as Ok<List<GuestCartItem>>).value,
        [_capped],
      );
    });

    test('rejects a quantity outside 1 to 10', () async {
      await repository.writeGuestCart(const [_first]);

      final result = await repository.writeGuestCart(const [
        GuestCartItem(variantId: _variantId, qty: 11),
      ]);

      expect(result, isA<Err<void>>());
      expect((result as Err<void>).failure, isA<ValidationFailure>());
      expect(
        (await repository.readGuestCart() as Ok<List<GuestCartItem>>).value,
        [_first],
      );
    });

    test('rejects a non-uuid id', () async {
      final result = await repository.writeGuestCart(const [
        GuestCartItem(variantId: 'not-a-uuid', qty: 1),
      ]);

      expect(result, isA<Err<void>>());
      expect((result as Err<void>).failure, isA<ValidationFailure>());
      expect(
        (await repository.readGuestCart() as Ok<List<GuestCartItem>>).value,
        isEmpty,
      );
    });

    test('rejects a 51st distinct variant', () async {
      final items = [
        for (var i = 1; i <= 51; i++)
          GuestCartItem(variantId: _guestId(i), qty: 1),
      ];

      final result = await repository.writeGuestCart(items);

      expect(result, isA<Err<void>>());
      expect((result as Err<void>).failure, isA<ValidationFailure>());
      expect(
        (await repository.readGuestCart() as Ok<List<GuestCartItem>>).value,
        isEmpty,
      );
    });

    test('accepts 50 distinct variants', () async {
      final items = [
        for (var i = 1; i <= 50; i++)
          GuestCartItem(variantId: _guestId(i), qty: 1),
      ];

      final result = await repository.writeGuestCart(items);

      expect(result, isA<Ok<void>>());
      expect(
        (await repository.readGuestCart() as Ok<List<GuestCartItem>>).value,
        items,
      );
    });

    test(
      'two writes complete in call order and the last snapshot wins',
      () async {
        preferences.pauseNextWrite();
        final firstWrite = repository.writeGuestCart(const [_first]);
        final secondWrite = repository.writeGuestCart(const [_first, _second]);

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
        expect(
          (await repository.readGuestCart() as Ok<List<GuestCartItem>>).value,
          [_first, _second],
        );
      },
    );

    test('maps a failed write and still accepts a later snapshot', () async {
      await repository.writeGuestCart(const [_first]);
      preferences.failNextWrite();

      final failed = await repository.writeGuestCart(const [_updated]);
      final later = await repository.writeGuestCart(const [_second]);

      expect(failed, isA<Err<void>>());
      expect((failed as Err<void>).failure, isA<UnexpectedFailure>());
      expect(later, isA<Ok<void>>());
      expect(
        (await repository.readGuestCart() as Ok<List<GuestCartItem>>).value,
        [_second],
      );
    });

    test('retry after a failed write stores the latest snapshot', () async {
      await repository.writeGuestCart(const [_first]);
      preferences.failNextWrite();

      final failed = await repository.writeGuestCart(const [_updated]);
      final retry = await repository.writeGuestCart(const [_updated]);
      await repository.flushGuestWrites();

      expect(failed, isA<Err<void>>());
      expect(retry, isA<Ok<void>>());
      expect(
        (await repository.readGuestCart() as Ok<List<GuestCartItem>>).value,
        [_updated],
      );
    });
  });

  group('flushGuestWrites', () {
    test('waits for an in-flight write and a queued write', () async {
      preferences.pauseNextWrite();
      final firstWrite = repository.writeGuestCart(const [_first]);
      final secondWrite = repository.writeGuestCart(const [_updated]);
      var flushed = false;
      final flush = repository.flushGuestWrites().then((result) {
        flushed = true;
        return result;
      });

      await Future<void>.delayed(Duration.zero);
      expect(flushed, isFalse);

      preferences.resumeWrite();
      await firstWrite;
      await secondWrite;
      final result = await flush;

      expect(result, isA<Ok<void>>());
      expect(
        (await repository.readGuestCart() as Ok<List<GuestCartItem>>).value,
        [_updated],
      );
    });

    test('fails after a failed latest write', () async {
      preferences.failNextWrite();
      await repository.writeGuestCart(const [_first]);

      final result = await repository.flushGuestWrites();
      final read = await repository.readGuestCart();

      expect(result, isA<Err<void>>());
      expect((result as Err<void>).failure, isA<UnexpectedFailure>());
      expect(read, isA<Ok<List<GuestCartItem>>>());
      expect((read as Ok<List<GuestCartItem>>).value, isEmpty);
    });

    test('succeeds after a later successful write', () async {
      preferences.failNextWrite();
      await repository.writeGuestCart(const [_first]);
      await repository.writeGuestCart(const [_second]);

      final result = await repository.flushGuestWrites();

      expect(result, isA<Ok<void>>());
      expect(
        (await repository.readGuestCart() as Ok<List<GuestCartItem>>).value,
        [_second],
      );
    });

    test('succeeds after a successful retry', () async {
      preferences.failNextWrite();
      await repository.writeGuestCart(const [_first]);
      await repository.writeGuestCart(const [_first]);

      final result = await repository.flushGuestWrites();

      expect(result, isA<Ok<void>>());
      expect(
        (await repository.readGuestCart() as Ok<List<GuestCartItem>>).value,
        [_first],
      );
    });
  });

  group('clearGuestCart', () {
    test('empties storage', () async {
      await repository.writeGuestCart(const [_first]);

      final result = await repository.clearGuestCart();

      expect(result, isA<Ok<void>>());
      expect(
        (await repository.readGuestCart() as Ok<List<GuestCartItem>>).value,
        isEmpty,
      );
    });
  });

  group('mergeGuestCart', () {
    test('decodes cart, adjusted, and removed', () async {
      source.mergePayload = {
        'cart': [_lineRow(quantity: 4)],
        'adjusted': [
          {'variant_id': _variantId, 'requested': 8, 'applied': 4},
        ],
        'removed': [
          {'variant_id': _secondVariantId, 'reason': 'out_of_stock'},
        ],
      };

      final result = await repository.mergeGuestCart(const [_updated, _second]);

      expect(source.mergedItems, [
        {'variant_id': _variantId, 'qty': 4},
        {'variant_id': _secondVariantId, 'qty': 1},
      ]);
      expect(result, isA<Ok<GuestCartMergeResult>>());
      final merged = (result as Ok<GuestCartMergeResult>).value;
      expect(merged.cart.single.quantity, 4);
      expect(merged.adjusted, [
        const GuestCartMergeAdjustment(
          variantId: _variantId,
          requested: 8,
          applied: 4,
        ),
      ]);
      expect(merged.removed, [
        const GuestCartMergeRemoval(
          variantId: _secondVariantId,
          reason: GuestCartMergeRemovalReason.outOfStock,
        ),
      ]);
    });

    test('accepts empty adjusted and removed lists', () async {
      source.mergePayload = {
        'cart': [_lineRow()],
        'adjusted': <Map<String, dynamic>>[],
        'removed': <Map<String, dynamic>>[],
      };

      final result = await repository.mergeGuestCart(const [_first]);

      expect(result, isA<Ok<GuestCartMergeResult>>());
      final merged = (result as Ok<GuestCartMergeResult>).value;
      expect(merged.adjusted, isEmpty);
      expect(merged.removed, isEmpty);
    });

    test('maps a malformed payload to an unexpected failure', () async {
      source.mergePayload = {
        'cart': [_lineRow()],
        'adjusted': [
          {'variant_id': _variantId, 'requested': 8},
        ],
        'removed': <Map<String, dynamic>>[],
      };

      final result = await repository.mergeGuestCart(const [_first]);

      expect(result, isA<Err<GuestCartMergeResult>>());
      expect(
        (result as Err<GuestCartMergeResult>).failure,
        isA<UnexpectedFailure>(),
      );
    });

    test('maps an invalid quantity to a validation failure', () async {
      source.error = const PostgrestException(
        message: 'INVALID_QUANTITY',
        hint: 'INVALID_QUANTITY',
      );

      final result = await repository.mergeGuestCart(const [_first]);

      expect(result, isA<Err<GuestCartMergeResult>>());
      expect(
        (result as Err<GuestCartMergeResult>).failure,
        isA<ValidationFailure>(),
      );
    });

    test('maps a socket exception to a network failure', () async {
      source.error = const SocketException('failed');

      final result = await repository.mergeGuestCart(const [_first]);

      expect(result, isA<Err<GuestCartMergeResult>>());
      expect(
        (result as Err<GuestCartMergeResult>).failure,
        isA<NetworkFailure>(),
      );
    });
  });
}

Future<void> _expectHint(
  Future<Result<List<CartLine>>> Function() read, {
  required String hint,
  required _FakeCartRemoteDataSource source,
  required Matcher failure,
}) async {
  source.error = PostgrestException(message: hint, hint: hint);

  final result = await read();

  expect(result, isA<Err<List<CartLine>>>());
  expect((result as Err<List<CartLine>>).failure, failure);
}

Map<String, dynamic> _lineRow({
  String id = _lineId,
  String variantId = _variantId,
  String createdAt = '2026-06-17T17:00:00Z',
  int quantity = 2,
}) {
  return {
    'id': id,
    'created_at': createdAt,
    'variant_id': variantId,
    'product_id': _productId,
    'quantity': quantity,
    'unit_price_piasters': 4899000,
    'name': 'Galaxy S24 Ultra 5G',
    'color': 'Titanium Gray',
    'storage_or_size': '256 GB',
    'thumbnail_path': 'phones/galaxy-s24-ultra-5g/titanium-gray/1.png',
    'stock': 4,
    'is_available': true,
    'is_short': true,
  };
}

String _guestId(int n) {
  return 'a3000000-0000-4000-8000-${n.toString().padLeft(12, '0')}';
}

final class _FakeCartRemoteDataSource implements CartRemoteDataSource {
  List<Map<String, dynamic>> rows = const [];
  Map<String, dynamic> mergePayload = const {
    'cart': <Map<String, dynamic>>[],
    'adjusted': <Map<String, dynamic>>[],
    'removed': <Map<String, dynamic>>[],
  };
  Object? error;
  String? variantId;
  int? quantity;
  int removeCalls = 0;
  List<Map<String, dynamic>>? mergedItems;

  @override
  Future<List<Map<String, dynamic>>> fetchCart() {
    _throwIfNeeded();
    return Future<List<Map<String, dynamic>>>.value(rows);
  }

  @override
  Future<List<Map<String, dynamic>>> setQuantity({
    required String variantId,
    required int quantity,
  }) {
    _throwIfNeeded();
    this.variantId = variantId;
    this.quantity = quantity;
    return Future<List<Map<String, dynamic>>>.value(rows);
  }

  @override
  Future<List<Map<String, dynamic>>> removeItem({required String variantId}) {
    _throwIfNeeded();
    this.variantId = variantId;
    removeCalls++;
    return Future<List<Map<String, dynamic>>>.value(rows);
  }

  @override
  Future<Map<String, dynamic>> mergeGuestCart(
    List<Map<String, dynamic>> items,
  ) {
    _throwIfNeeded();
    mergedItems = items;
    return Future<Map<String, dynamic>>.value(mergePayload);
  }

  void _throwIfNeeded() {
    final thrown = error;
    if (thrown != null) {
      throw thrown;
    }
  }
}

final class _FakeGuestCartPreferences implements GuestCartPreferences {
  final Map<String, String> disk = {};
  final Map<String, String> cache = {};
  final List<String> completedWrites = [];
  int startedWrites = 0;
  Completer<void>? _pause;
  var _failNextWrite = false;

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
      throw Exception('write failed');
    }
    disk[key] = value;
    completedWrites.add(value);
  }

  @override
  Future<void> remove(String key) async {
    cache.remove(key);
    if (_failNextWrite) {
      _failNextWrite = false;
      throw Exception('write failed');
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
