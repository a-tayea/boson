import 'dart:io';

import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/orders/data/datasources/order_remote_data_source.dart';
import 'package:boson/features/orders/data/repositories/supabase_order_repository.dart';
import 'package:boson/features/orders/domain/entities/cart_total.dart';
import 'package:boson/features/orders/domain/entities/order.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _orderId = 'a6000000-0000-4000-8000-000000000001';
const _itemId = 'a6100000-0000-4000-8000-000000000001';
const _variantId = 'a3000000-0000-4000-8000-000000000001';
const _key = 'a6400000-0000-4000-8000-000000000001';

void main() {
  late _FakeOrderRemoteDataSource source;
  late SupabaseOrderRepository repository;

  setUp(() {
    source = _FakeOrderRemoteDataSource();
    repository = SupabaseOrderRepository(source);
  });

  group('getCartTotal', () {
    test('returns the parsed total', () async {
      source.totalRow = {'subtotal': 40000, 'shipping': 5000, 'total': 45000};

      final result = await repository.getCartTotal();

      expect(result, isA<Ok<CartTotal>>());
      expect(
        (result as Ok<CartTotal>).value,
        const CartTotal(subtotal: 40000, shipping: 5000, total: 45000),
      );
    });

    test('maps a missing session to an auth failure', () async {
      await _expectHint(
        repository.getCartTotal,
        hint: 'NOT_AUTHENTICATED',
        source: source,
        failure: isA<AuthFailure>(),
      );
    });

    test('maps a changed total to a price failure', () async {
      await _expectHint(
        repository.getCartTotal,
        hint: 'TOTAL_CHANGED',
        source: source,
        failure: isA<PriceChangedFailure>(),
      );
    });

    test('maps a socket exception to a network failure', () async {
      source.error = const SocketException('failed');

      final result = await repository.getCartTotal();

      expect(result, isA<Err<CartTotal>>());
      expect((result as Err<CartTotal>).failure, isA<NetworkFailure>());
    });

    test('maps a bad row to an unexpected failure', () async {
      source.totalRow = {'subtotal': 40000, 'shipping': 5000, 'total': 1};

      final result = await repository.getCartTotal();

      expect(result, isA<Err<CartTotal>>());
      expect((result as Err<CartTotal>).failure, isA<UnexpectedFailure>());
    });

    test('maps a malformed payload to an unexpected failure', () async {
      source.error = const FormatException('cart_total');

      final result = await repository.getCartTotal();

      expect(result, isA<Err<CartTotal>>());
      expect((result as Err<CartTotal>).failure, isA<UnexpectedFailure>());
    });

    test('programming errors propagate', () {
      source.error = ArgumentError('bug');

      expect(repository.getCartTotal(), throwsArgumentError);
    });
  });

  group('placeOrder', () {
    test('forwards the expected total and key', () async {
      source.placedId = _orderId;

      final result = await repository.placeOrder(
        expectedTotalPiasters: 45000,
        idempotencyKey: _key,
      );

      expect(source.expectedTotalPiasters, 45000);
      expect(source.idempotencyKey, _key);
      expect(result, isA<Ok<String>>());
      expect((result as Ok<String>).value, _orderId);
    });

    test('maps a missing session to an auth failure', () async {
      await _expectPlaceHint(
        repository,
        source,
        hint: 'NOT_AUTHENTICATED',
        failure: isA<AuthFailure>(),
      );
    });

    test('maps a missing key to an unexpected failure', () async {
      await _expectPlaceHint(
        repository,
        source,
        hint: 'IDEMPOTENCY_KEY_REQUIRED',
        failure: isA<UnexpectedFailure>(),
      );
    });

    test('maps a changed total to a price failure', () async {
      await _expectPlaceHint(
        repository,
        source,
        hint: 'TOTAL_CHANGED',
        failure: isA<PriceChangedFailure>(),
      );
    });

    test('maps a missing cart to a server failure', () async {
      await _expectPlaceHint(
        repository,
        source,
        hint: 'CART_MISSING',
        failure: isA<ServerFailure>(),
      );
    });

    test('maps an empty cart to a validation failure', () async {
      await _expectPlaceHint(
        repository,
        source,
        hint: 'CART_EMPTY',
        failure: isA<ValidationFailure>(),
      );
    });

    test('maps a missing address to a validation failure', () async {
      await _expectPlaceHint(
        repository,
        source,
        hint: 'ADDRESS_REQUIRED',
        failure: isA<ValidationFailure>(),
      );
    });

    test('maps a missing phone to a validation failure', () async {
      await _expectPlaceHint(
        repository,
        source,
        hint: 'PHONE_REQUIRED',
        failure: isA<ValidationFailure>(),
      );
    });

    test('maps an unavailable item to a stock failure', () async {
      await _expectPlaceHint(
        repository,
        source,
        hint: 'ITEM_UNAVAILABLE',
        failure: isA<StockFailure>(),
      );
    });

    test('maps insufficient stock to a stock failure', () async {
      await _expectPlaceHint(
        repository,
        source,
        hint: 'INSUFFICIENT_STOCK',
        failure: isA<StockFailure>(),
      );
    });

    test('maps a socket exception to a network failure', () async {
      source.error = const SocketException('failed');

      final result = await repository.placeOrder(
        expectedTotalPiasters: 45000,
        idempotencyKey: _key,
      );

      expect(result, isA<Err<String>>());
      expect((result as Err<String>).failure, isA<NetworkFailure>());
    });

    test('programming errors propagate', () {
      source.error = ArgumentError('bug');

      expect(
        repository.placeOrder(
          expectedTotalPiasters: 45000,
          idempotencyKey: _key,
        ),
        throwsArgumentError,
      );
    });
  });

  group('getOrderDetails', () {
    test('returns the parsed order', () async {
      source.orderRow = _orderRow();

      final result = await repository.getOrderDetails(_orderId);

      expect(source.detailsId, _orderId);
      expect(result, isA<Ok<Order>>());
      final order = (result as Ok<Order>).value;
      expect(order.id, _orderId);
      expect(order.items.single.variantId, _variantId);
    });

    test('a malformed id is not found', () async {
      final result = await repository.getOrderDetails('not-a-uuid');

      expect(source.detailsId, isNull);
      expect(result, isA<Err<Order>>());
      expect((result as Err<Order>).failure, isA<NotFoundFailure>());
    });

    test('a missing row is not found', () async {
      final result = await repository.getOrderDetails(_orderId);

      expect(result, isA<Err<Order>>());
      expect((result as Err<Order>).failure, isA<NotFoundFailure>());
    });

    test('maps a missing single row to not found', () async {
      source.error = const PostgrestException(
        message: 'no rows',
        code: 'PGRST116',
      );

      final result = await repository.getOrderDetails(_orderId);

      expect(result, isA<Err<Order>>());
      expect((result as Err<Order>).failure, isA<NotFoundFailure>());
    });

    test('maps a socket exception to a network failure', () async {
      source.error = const SocketException('failed');

      final result = await repository.getOrderDetails(_orderId);

      expect(result, isA<Err<Order>>());
      expect((result as Err<Order>).failure, isA<NetworkFailure>());
    });

    test('maps a bad row to an unexpected failure', () async {
      source.orderRow = _orderRow(id: 'not-a-uuid');

      final result = await repository.getOrderDetails(_orderId);

      expect(result, isA<Err<Order>>());
      expect((result as Err<Order>).failure, isA<UnexpectedFailure>());
    });

    test('programming errors propagate', () {
      source.error = ArgumentError('bug');

      expect(repository.getOrderDetails(_orderId), throwsArgumentError);
    });
  });

  group('getOrders', () {
    test('returns the parsed page', () async {
      source.orderRows = [_orderRow()];

      final result = await repository.getOrders(offset: 0, limit: 9);

      expect(source.listOffset, 0);
      expect(source.listLimit, 9);
      expect(result, isA<Ok<List<Order>>>());
      expect((result as Ok<List<Order>>).value.single.id, _orderId);
    });

    test('an empty history is an empty list', () async {
      source.orderRows = const [];

      final result = await repository.getOrders(offset: 0, limit: 9);

      expect(result, isA<Ok<List<Order>>>());
      expect((result as Ok<List<Order>>).value, isEmpty);
    });

    test('maps a socket exception to a network failure', () async {
      source.error = const SocketException('failed');

      final result = await repository.getOrders(offset: 0, limit: 9);

      expect(result, isA<Err<List<Order>>>());
      expect((result as Err<List<Order>>).failure, isA<NetworkFailure>());
    });

    test('maps a missing session to an auth failure', () async {
      await _expectHint(
        () => repository.getOrders(offset: 0, limit: 9),
        hint: 'NOT_AUTHENTICATED',
        source: source,
        failure: isA<AuthFailure>(),
      );
    });

    test('maps a bad row to an unexpected failure', () async {
      source.orderRows = [_orderRow(id: 'not-a-uuid')];

      final result = await repository.getOrders(offset: 0, limit: 9);

      expect(result, isA<Err<List<Order>>>());
      expect((result as Err<List<Order>>).failure, isA<UnexpectedFailure>());
    });

    test('a negative offset is a programming error', () {
      expect(
        () => repository.getOrders(offset: -1, limit: 9),
        throwsArgumentError,
      );
    });

    test('a limit below 1 is a programming error', () {
      expect(
        () => repository.getOrders(offset: 0, limit: 0),
        throwsArgumentError,
      );
    });
  });

  group('cancelOrder', () {
    test('forwards the order id', () async {
      final result = await repository.cancelOrder(_orderId);

      expect(source.cancelId, _orderId);
      expect(result, isA<Ok<void>>());
    });

    test('a malformed id is not found', () async {
      final result = await repository.cancelOrder('not-a-uuid');

      expect(source.cancelId, isNull);
      expect(result, isA<Err<void>>());
      expect((result as Err<void>).failure, isA<NotFoundFailure>());
    });

    test('maps cannot-cancel to a validation failure', () async {
      await _expectHint(
        () => repository.cancelOrder(_orderId),
        hint: 'CANNOT_CANCEL',
        source: source,
        failure: isA<ValidationFailure>(),
      );
    });

    test('maps a missing session to an auth failure', () async {
      await _expectHint(
        () => repository.cancelOrder(_orderId),
        hint: 'NOT_AUTHENTICATED',
        source: source,
        failure: isA<AuthFailure>(),
      );
    });

    test('maps a socket exception to a network failure', () async {
      source.error = const SocketException('failed');

      final result = await repository.cancelOrder(_orderId);

      expect(result, isA<Err<void>>());
      expect((result as Err<void>).failure, isA<NetworkFailure>());
    });

    test('programming errors propagate', () {
      source.error = ArgumentError('bug');

      expect(repository.cancelOrder(_orderId), throwsArgumentError);
    });
  });
}

Future<void> _expectPlaceHint(
  SupabaseOrderRepository repository,
  _FakeOrderRemoteDataSource source, {
  required String hint,
  required Matcher failure,
}) {
  return _expectHint(
    () => repository.placeOrder(
      expectedTotalPiasters: 45000,
      idempotencyKey: _key,
    ),
    hint: hint,
    source: source,
    failure: failure,
  );
}

Future<void> _expectHint<T>(
  Future<Result<T>> Function() read, {
  required String hint,
  required _FakeOrderRemoteDataSource source,
  required Matcher failure,
}) async {
  source.error = PostgrestException(message: hint, hint: hint);

  final result = await read();

  expect(result, isA<Err<T>>());
  expect((result as Err<T>).failure, failure);
}

Map<String, dynamic> _orderRow({String id = _orderId}) {
  return {
    'id': id,
    'order_number': 1,
    'status': 'pending',
    'payment_method': 'cod',
    'payment_status': 'pending',
    'shipping_fee_piasters': 5000,
    'subtotal_piasters': 40000,
    'total_piasters': 45000,
    'address_snapshot': {
      'line': '12 Nile St',
      'city': 'Cairo',
      'area': 'Zamalek',
    },
    'phone_snapshot': '+201012345678',
    'full_name_snapshot': 'Ada Lovelace',
    'created_at': '2026-06-17T17:00:00Z',
    'order_items': [
      {
        'id': _itemId,
        'variant_id': _variantId,
        'quantity': 2,
        'unit_price_piasters': 20000,
        'name_snapshot': 'Order phone',
        'color_snapshot': 'Black',
        'size_snapshot': '128 GB',
        'image_snapshot': 'orders/a.png',
      },
    ],
  };
}

final class _FakeOrderRemoteDataSource implements OrderRemoteDataSource {
  Map<String, dynamic> totalRow = const {
    'subtotal': 0,
    'shipping': 0,
    'total': 0,
  };
  Map<String, dynamic>? orderRow;
  List<Map<String, dynamic>> orderRows = const [];
  String placedId = _orderId;
  Object? error;
  int? expectedTotalPiasters;
  String? idempotencyKey;
  String? detailsId;
  int? listOffset;
  int? listLimit;
  String? cancelId;

  @override
  Future<Map<String, dynamic>> fetchCartTotal() {
    _throwIfNeeded();
    return Future<Map<String, dynamic>>.value(totalRow);
  }

  @override
  Future<String> placeOrder({
    required int expectedTotalPiasters,
    required String idempotencyKey,
  }) {
    _throwIfNeeded();
    this.expectedTotalPiasters = expectedTotalPiasters;
    this.idempotencyKey = idempotencyKey;
    return Future<String>.value(placedId);
  }

  @override
  Future<Map<String, dynamic>?> fetchOrderDetails(String id) {
    _throwIfNeeded();
    detailsId = id;
    return Future<Map<String, dynamic>?>.value(orderRow);
  }

  @override
  Future<List<Map<String, dynamic>>> fetchOrders({
    required int offset,
    required int limit,
  }) {
    _throwIfNeeded();
    listOffset = offset;
    listLimit = limit;
    return Future<List<Map<String, dynamic>>>.value(orderRows);
  }

  @override
  Future<void> cancelOrder(String id) {
    _throwIfNeeded();
    cancelId = id;
    return Future<void>.value();
  }

  void _throwIfNeeded() {
    final thrown = error;
    if (thrown != null) {
      throw thrown;
    }
  }
}
