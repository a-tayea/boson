import 'package:boson/core/error/result.dart';
import 'package:boson/features/cart/domain/entities/cart_line.dart';

/// Authenticated cart reads and writes, mapped to [Result].
///
/// Implementations catch database exceptions at this boundary. Image fields
/// stay relative storage keys. Line order is the order `get_cart` returns.
abstract interface class CartRepository {
  /// The signed-in user's cart.
  ///
  /// An empty list is a cart with no lines, including a missing cart row.
  /// Inactive, out-of-stock, and short lines are included.
  Future<Result<List<CartLine>>> getCart();

  /// Sets [variantId] to an absolute [quantity] and returns the cart.
  ///
  /// The server checks the 1–10 range, availability, and stock. This method
  /// forwards [quantity] as given.
  Future<Result<List<CartLine>>> setQuantity({
    required String variantId,
    required int quantity,
  });

  /// Removes [variantId] and returns the cart.
  ///
  /// A missing line is still a success. The server returns the cart that
  /// remains.
  Future<Result<List<CartLine>>> removeItem({required String variantId});
}
