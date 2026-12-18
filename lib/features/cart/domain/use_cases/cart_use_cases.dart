import 'package:boson/core/error/result.dart';
import 'package:boson/features/cart/domain/entities/cart_line.dart';
import 'package:boson/features/cart/domain/repositories/cart_repository.dart';

/// Loads the signed-in user's cart.
///
/// Forwards to [CartRepository]. The bloc calls this instead of Supabase.
final class GetCart {
  /// Creates a use case that calls [repository].
  const GetCart(this._repository);

  final CartRepository _repository;

  /// Returns the repository result.
  Future<Result<List<CartLine>>> call() => _repository.getCart();
}

/// Sets one variant to an absolute quantity.
///
/// Forwards to [CartRepository]. The add cap is applied by the caller before
/// this runs.
final class SetCartQuantity {
  /// Creates a use case that calls [repository].
  const SetCartQuantity(this._repository);

  final CartRepository _repository;

  /// Returns the repository result for [variantId] and [quantity].
  Future<Result<List<CartLine>>> call({
    required String variantId,
    required int quantity,
  }) {
    return _repository.setQuantity(variantId: variantId, quantity: quantity);
  }
}

/// Removes one variant from the cart.
///
/// Forwards to [CartRepository].
final class RemoveCartItem {
  /// Creates a use case that calls [repository].
  const RemoveCartItem(this._repository);

  final CartRepository _repository;

  /// Returns the repository result for [variantId].
  Future<Result<List<CartLine>>> call({required String variantId}) {
    return _repository.removeItem(variantId: variantId);
  }
}
