import 'package:boson/core/error/result.dart';
import 'package:boson/features/cart/domain/entities/cart_line.dart';
import 'package:boson/features/cart/domain/entities/guest_cart_item.dart';
import 'package:boson/features/cart/domain/entities/guest_cart_merge_result.dart';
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

/// Loads the last successfully persisted guest cart.
///
/// Forwards to [CartRepository]. Hydration and prune stay with the caller.
final class ReadGuestCart {
  /// Creates a use case that calls [repository].
  const ReadGuestCart(this._repository);

  final CartRepository _repository;

  /// Returns the repository result.
  Future<Result<List<GuestCartItem>>> call() => _repository.readGuestCart();
}

/// Persists the guest cart.
///
/// Forwards to [CartRepository]. Input caps are repository rules.
final class WriteGuestCart {
  /// Creates a use case that calls [repository].
  const WriteGuestCart(this._repository);

  final CartRepository _repository;

  /// Returns the repository result for [items].
  Future<Result<void>> call(List<GuestCartItem> items) {
    return _repository.writeGuestCart(items);
  }
}

/// Removes the stored guest cart.
///
/// Forwards to [CartRepository].
final class ClearGuestCart {
  /// Creates a use case that calls [repository].
  const ClearGuestCart(this._repository);

  final CartRepository _repository;

  /// Returns the repository result.
  Future<Result<void>> call() => _repository.clearGuestCart();
}

/// Waits for pending guest writes.
///
/// Forwards to [CartRepository]. A leftover persist failure is reported
/// here, not by [ReadGuestCart].
final class FlushGuestWrites {
  /// Creates a use case that calls [repository].
  const FlushGuestWrites(this._repository);

  final CartRepository _repository;

  /// Returns the repository result.
  Future<Result<void>> call() => _repository.flushGuestWrites();
}

/// Merges a persisted guest cart into the signed-in cart.
///
/// Forwards to [CartRepository]. Clearing local storage after success is
/// the caller's job.
final class MergeGuestCart {
  /// Creates a use case that calls [repository].
  const MergeGuestCart(this._repository);

  final CartRepository _repository;

  /// Returns the repository result for [items].
  Future<Result<GuestCartMergeResult>> call(List<GuestCartItem> items) {
    return _repository.mergeGuestCart(items);
  }
}
