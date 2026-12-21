import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/cart/domain/entities/cart_line.dart';
import 'package:boson/features/cart/domain/entities/guest_cart_item.dart';
import 'package:boson/features/cart/domain/entities/guest_cart_merge_result.dart';

/// Cart reads and writes, mapped to [Result].
///
/// Guest methods use local storage. Signed-in methods use the cart RPCs.
/// The caller chooses the source. Implementations catch storage and
/// database exceptions at this boundary. Image fields stay relative
/// storage keys. Remote line order is the order `get_cart` returns.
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

  /// The last successfully persisted guest cart.
  ///
  /// Waits for pending guest writes to settle, then returns stored ids and
  /// quantities. A failed latest write does not make this read fail. Display
  /// fields are not included. Missing or inactive ids stay in the list.
  Future<Result<List<GuestCartItem>>> readGuestCart();

  /// Persists [items] as the guest cart.
  ///
  /// A quantity outside 1–10, a non-uuid id, or more than 50 distinct
  /// variants is [ValidationFailure] and does not write. Duplicate ids
  /// collapse to the maximum quantity.
  Future<Result<void>> writeGuestCart(List<GuestCartItem> items);

  /// Removes the stored guest cart.
  Future<Result<void>> clearGuestCart();

  /// Waits for every pending guest write.
  ///
  /// A failed latest persist is returned as a failure. A successful flush
  /// means the next [readGuestCart] is the latest persisted snapshot.
  Future<Result<void>> flushGuestWrites();

  /// Merges [items] into the signed-in cart.
  ///
  /// Does not read, flush, or clear local guest storage. [items] is the
  /// persisted guest snapshot chosen by the caller.
  Future<Result<GuestCartMergeResult>> mergeGuestCart(
    List<GuestCartItem> items,
  );
}
