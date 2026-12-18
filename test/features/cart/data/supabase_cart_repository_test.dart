import 'dart:io';

import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/cart/data/datasources/cart_remote_data_source.dart';
import 'package:boson/features/cart/data/repositories/supabase_cart_repository.dart';
import 'package:boson/features/cart/domain/entities/cart_line.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _lineId = 'a4000000-0000-4000-8000-000000000001';
const _secondLineId = 'a4000000-0000-4000-8000-000000000002';
const _variantId = 'a3000000-0000-4000-8000-000000000001';
const _secondVariantId = 'a3000000-0000-4000-8000-000000000002';
const _productId = 'a2000000-0000-4000-8000-000000000001';

void main() {
  late _FakeCartRemoteDataSource source;
  late SupabaseCartRepository repository;

  setUp(() {
    source = _FakeCartRemoteDataSource();
    repository = SupabaseCartRepository(source);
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

final class _FakeCartRemoteDataSource implements CartRemoteDataSource {
  List<Map<String, dynamic>> rows = const [];
  Object? error;
  String? variantId;
  int? quantity;
  int removeCalls = 0;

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

  void _throwIfNeeded() {
    final thrown = error;
    if (thrown != null) {
      throw thrown;
    }
  }
}
