import 'package:boson/core/error/result.dart';
import 'package:boson/features/orders/domain/entities/cart_total.dart';
import 'package:boson/features/orders/domain/entities/order.dart';
import 'package:boson/features/orders/domain/repositories/order_repository.dart';

/// Loads the server cart total for checkout.
///
/// Forwards to [OrderRepository]. The bloc calls this instead of Supabase.
final class GetCartTotal {
  /// Creates a use case that calls [repository].
  const GetCartTotal(this._repository);

  final OrderRepository _repository;

  /// Returns the repository result.
  Future<Result<CartTotal>> call() => _repository.getCartTotal();
}

/// Places the current cart with an expected total and idempotency key.
///
/// Forwards to [OrderRepository]. The server owns empty-cart, stock,
/// address, phone, and total checks.
final class PlaceOrder {
  /// Creates a use case that calls [repository].
  const PlaceOrder(this._repository);

  final OrderRepository _repository;

  /// Returns the order uuid for this key.
  Future<Result<String>> call({
    required int expectedTotalPiasters,
    required String idempotencyKey,
  }) {
    return _repository.placeOrder(
      expectedTotalPiasters: expectedTotalPiasters,
      idempotencyKey: idempotencyKey,
    );
  }
}

/// Loads one order by uuid.
///
/// Forwards to [OrderRepository].
final class GetOrderDetails {
  /// Creates a use case that calls [repository].
  const GetOrderDetails(this._repository);

  final OrderRepository _repository;

  /// Returns the repository result for [id].
  Future<Result<Order>> call(String id) => _repository.getOrderDetails(id);
}

/// Loads one page of the signed-in user's orders.
///
/// Forwards to [OrderRepository]. Ordering and snapshots stay in the
/// repository.
final class GetOrders {
  /// Creates a use case that calls [repository].
  const GetOrders(this._repository);

  final OrderRepository _repository;

  /// Returns the repository result for [offset] and [limit].
  Future<Result<List<Order>>> call({required int offset, required int limit}) {
    return _repository.getOrders(offset: offset, limit: limit);
  }
}

/// Cancels one pending order.
///
/// Forwards to [OrderRepository]. Stock restoration stays on the server.
final class CancelOrder {
  /// Creates a use case that calls [repository].
  const CancelOrder(this._repository);

  final OrderRepository _repository;

  /// Returns the repository result for [id].
  Future<Result<void>> call(String id) => _repository.cancelOrder(id);
}
