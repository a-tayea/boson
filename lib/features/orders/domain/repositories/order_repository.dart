import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/orders/domain/entities/cart_total.dart';
import 'package:boson/features/orders/domain/entities/order.dart';

/// Authenticated checkout totals, placement, and order details, mapped to
/// [Result].
///
/// Implementations catch database exceptions at this boundary. Details read
/// snapshots. This interface does not list orders or cancel them.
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
}
