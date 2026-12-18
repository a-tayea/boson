import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/orders/domain/entities/cart_total.dart';
import 'package:boson/features/orders/domain/entities/order.dart';
import 'package:boson/features/orders/domain/entities/order_item.dart';
import 'package:boson/features/orders/domain/repositories/order_repository.dart';
import 'package:boson/features/orders/domain/use_cases/order_use_cases.dart';
import 'package:flutter_test/flutter_test.dart';

const _total = CartTotal(subtotal: 40000, shipping: 5000, total: 45000);
const _orderId = 'a6000000-0000-4000-8000-000000000001';
const _key = 'a6400000-0000-4000-8000-000000000001';

final _order = Order(
  id: _orderId,
  orderNumber: 1,
  status: 'pending',
  paymentMethod: 'cod',
  paymentStatus: 'pending',
  shippingFeePiasters: 5000,
  subtotalPiasters: 40000,
  totalPiasters: 45000,
  addressLine: '12 Nile St',
  city: 'Cairo',
  area: 'Zamalek',
  phoneSnapshot: '+201012345678',
  fullNameSnapshot: 'Ada Lovelace',
  createdAt: DateTime.utc(2026, 6, 17, 17),
  items: const [
    OrderItem(
      id: 'a6100000-0000-4000-8000-000000000001',
      variantId: 'a3000000-0000-4000-8000-000000000001',
      quantity: 2,
      unitPricePiasters: 20000,
      nameSnapshot: 'Order phone',
      colorSnapshot: 'Black',
      sizeSnapshot: '128 GB',
      imageSnapshot: 'orders/a.png',
    ),
  ],
);

void main() {
  const totalResult = Ok<CartTotal>(_total);
  const placed = Ok<String>(_orderId);
  final details = Ok<Order>(_order);
  const missing = Err<Order>(NotFoundFailure());

  group('GetCartTotal', () {
    test('forwards the call', () async {
      final repository = _FakeOrderRepository(total: totalResult);

      final actual = await GetCartTotal(repository).call();

      expect(actual, same(totalResult));
      expect(repository.totalCalls, 1);
    });
  });

  group('PlaceOrder', () {
    test('forwards the expected total and key', () async {
      final repository = _FakeOrderRepository(placed: placed);

      final actual = await PlaceOrder(repository)
          .call(expectedTotalPiasters: 45000, idempotencyKey: _key);

      expect(actual, same(placed));
      expect(repository.expectedTotalPiasters, 45000);
      expect(repository.idempotencyKey, _key);
    });
  });

  group('GetOrderDetails', () {
    test('forwards the order id', () async {
      final repository = _FakeOrderRepository(details: details);

      final actual = await GetOrderDetails(repository).call(_orderId);

      expect(actual, same(details));
      expect(repository.detailsId, _orderId);
    });

    test('forwards a missing order', () async {
      final repository = _FakeOrderRepository(details: missing);

      final actual = await GetOrderDetails(repository).call(_orderId);

      expect(actual, same(missing));
    });
  });
}

final class _FakeOrderRepository implements OrderRepository {
  _FakeOrderRepository({
    this.total = const Ok(_total),
    this.placed = const Ok(_orderId),
    Result<Order>? details,
  }) : details = details ?? Ok(_order);

  final Result<CartTotal> total;
  final Result<String> placed;
  final Result<Order> details;
  int totalCalls = 0;
  int? expectedTotalPiasters;
  String? idempotencyKey;
  String? detailsId;

  @override
  Future<Result<CartTotal>> getCartTotal() {
    totalCalls++;
    return Future<Result<CartTotal>>.value(total);
  }

  @override
  Future<Result<String>> placeOrder({
    required int expectedTotalPiasters,
    required String idempotencyKey,
  }) {
    this.expectedTotalPiasters = expectedTotalPiasters;
    this.idempotencyKey = idempotencyKey;
    return Future<Result<String>>.value(placed);
  }

  @override
  Future<Result<Order>> getOrderDetails(String id) {
    detailsId = id;
    return Future<Result<Order>>.value(details);
  }
}
