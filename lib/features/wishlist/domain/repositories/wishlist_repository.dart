import 'package:boson/core/error/result.dart';

/// Authenticated wishlist reads and writes, mapped to [Result].
///
/// Implementations catch database exceptions at this boundary. Product ids
/// stay in `created_at DESC` order. RLS already limits rows to the current
/// user.
abstract interface class WishlistRepository {
  /// The signed-in user's wishlisted product ids, newest first.
  ///
  /// An empty list is a wishlist with no rows. This method does not load
  /// catalog listings.
  Future<Result<List<String>>> getProductIds();

  /// Sets whether [productId] is on the signed-in user's wishlist.
  ///
  /// [isWishlisted] true inserts the row. A duplicate insert is success.
  /// [isWishlisted] false deletes the row. A missing row is success.
  Future<Result<void>> setItem({
    required String productId,
    required bool isWishlisted,
  });
}
