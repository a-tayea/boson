import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/orders/domain/entities/cart_total.dart';
import 'package:boson/features/orders/domain/entities/order.dart';

/// Authenticated checkout totals, placement, history, details, and cancel,
/// mapped to [Result].
///
/// Implementations catch database exceptions at this boundary. List and
/// details read snapshots. This interface does not return `idempotency_key`.
abstract interface class OrderRepository {
  /// Server breakdown for the signed-in user's cart.
  ///
  /// An empty or missing cart is all zeros. Unavailable lines are still
  /// priced.
  Future<Result<CartTotal>> getCartTotal();

  /// Places the current cart, or returns the order already stored for
  /// [idempotencyKey].
  ///
  /// [expectedTotalPiasters] is the total the caller last loaded. The same
  /// key returns the existing order uuid even when the cart is empty or the
  /// expected total differs.
  Future<Result<String>> placeOrder({
    required int expectedTotalPiasters,
    required String idempotencyKey,
  });

  /// One order and its snapshot lines.
  ///
  /// A missing order, another user's order, and a malformed id are
  /// [NotFoundFailure].
  Future<Result<Order>> getOrderDetails(String id);

  /// The signed-in user's orders, newest first.
  ///
  /// [offset] is the number of rows to skip. [limit] is the number of rows
  /// to return. Ordering is `created_at DESC`, then `id ASC`, so offset
  /// pages stay stable when two orders share a timestamp. An empty history
  /// is an empty list.
  Future<Result<List<Order>>> getOrders({
    required int offset,
    required int limit,
  });

  /// Cancels [id] while it is still pending.
  ///
  /// Stock restoration is owned by `cancel_order`. A malformed id is
  /// [NotFoundFailure]. A non-owner or non-pending order is
  /// [ValidationFailure].
  Future<Result<void>> cancelOrder(String id);
}
