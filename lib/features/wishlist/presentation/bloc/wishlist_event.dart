import 'package:equatable/equatable.dart';

/// A wishlist command.
sealed class WishlistEvent extends Equatable {
  const WishlistEvent();

  @override
  List<Object?> get props => const [];
}

/// Loads wishlisted product ids because auth entered the signed-in state.
final class WishlistLoadRequested extends WishlistEvent {
  /// Creates a load.
  const WishlistLoadRequested();
}

/// Reloads ordered ids and listings for `/wishlist`, including Retry.
final class WishlistListRequested extends WishlistEvent {
  /// Creates a list load.
  const WishlistListRequested();
}

/// Sets whether [productId] is on the signed-in user's wishlist.
///
/// [isWishlisted] is the desired membership, not a toggle.
final class WishlistSetRequested extends WishlistEvent {
  /// Creates an idempotent set.
  const WishlistSetRequested({
    required this.productId,
    required this.isWishlisted,
  });

  /// Product id.
  final String productId;

  /// Desired membership after this event.
  final bool isWishlisted;

  @override
  List<Object?> get props => [productId, isWishlisted];
}

/// Clears the wishlist after sign-out.
final class WishlistResetRequested extends WishlistEvent {
  /// Creates a reset.
  const WishlistResetRequested();
}
