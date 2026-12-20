import 'package:boson/core/error/result.dart';
import 'package:boson/features/wishlist/domain/repositories/wishlist_repository.dart';

/// Loads the signed-in user's wishlisted product ids.
///
/// Forwards to [WishlistRepository]. The bloc calls this instead of Supabase.
final class GetWishlistProductIds {
  /// Creates a use case that calls [repository].
  const GetWishlistProductIds(this._repository);

  final WishlistRepository _repository;

  /// Returns the repository result.
  Future<Result<List<String>>> call() => _repository.getProductIds();
}

/// Sets whether a product is on the signed-in user's wishlist.
///
/// Forwards to [WishlistRepository]. Insert and delete are idempotent.
final class SetWishlistItem {
  /// Creates a use case that calls [repository].
  const SetWishlistItem(this._repository);

  final WishlistRepository _repository;

  /// Returns the repository result for [productId] and [isWishlisted].
  Future<Result<void>> call({
    required String productId,
    required bool isWishlisted,
  }) {
    return _repository.setItem(
      productId: productId,
      isWishlisted: isWishlisted,
    );
  }
}
