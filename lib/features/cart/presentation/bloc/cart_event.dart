import 'package:boson/features/cart/domain/entities/cart_line_seed.dart';
import 'package:equatable/equatable.dart';

/// A cart command.
sealed class CartEvent extends Equatable {
  const CartEvent();

  @override
  List<Object?> get props => const [];
}

/// Loads the signed-in cart with `get_cart`.
///
/// Auth no longer dispatches this. [CartAuthChanged] is the session event.
/// Checkout uses this after place, once the cart is settled. The bloc
/// ignores it while auth-entry flush or merge is in flight, after merge
/// failure, and while persist failure is blocking auth entry.
final class CartLoadRequested extends CartEvent {
  /// Creates a load.
  const CartLoadRequested();
}

/// Auth settled as signed in or not signed in.
///
/// [isAuthenticated] is the outcome already known from AuthBloc. The cart
/// chooses guest load, remote load, or merge. The binding does not.
final class CartAuthChanged extends CartEvent {
  /// Creates a session change for [isAuthenticated].
  const CartAuthChanged({required this.isAuthenticated});

  /// True when the session is [Authenticated].
  final bool isAuthenticated;

  @override
  List<Object?> get props => [isAuthenticated];
}

/// Retries a failed load, persist, merge, local clear, or reconciliation.
final class CartRetryRequested extends CartEvent {
  /// Creates a retry.
  const CartRetryRequested();
}

/// Adds [quantity] units of [variantId].
///
/// [quantity] is the amount to add, not the absolute line quantity. The bloc
/// reads the displayed quantity before it sends. [seed] is the display data
/// for a line the confirmed cart does not have yet.
final class CartAddRequested extends CartEvent {
  /// Creates an add of [quantity] units.
  const CartAddRequested({
    required this.variantId,
    required this.quantity,
    required this.seed,
  });

  /// Variant id.
  final String variantId;

  /// Units to add. At least 1.
  final int quantity;

  /// Display fields used when the line is not in the confirmed cart.
  final CartLineSeed seed;

  @override
  List<Object?> get props => [variantId, quantity, seed];
}

/// Sets [variantId] to an absolute [quantity].
final class CartQuantitySetRequested extends CartEvent {
  /// Creates an absolute set.
  const CartQuantitySetRequested({
    required this.variantId,
    required this.quantity,
  });

  /// Variant id.
  final String variantId;

  /// Absolute quantity to show and send.
  final int quantity;

  @override
  List<Object?> get props => [variantId, quantity];
}

/// Removes [variantId] from the cart.
final class CartRemoveRequested extends CartEvent {
  /// Creates a remove.
  const CartRemoveRequested(this.variantId);

  /// Variant id.
  final String variantId;

  @override
  List<Object?> get props => [variantId];
}

/// Reloads the guest cart after sign-out.
final class CartResetRequested extends CartEvent {
  /// Creates a reset.
  const CartResetRequested();
}
