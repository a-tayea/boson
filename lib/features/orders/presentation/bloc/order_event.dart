import 'package:equatable/equatable.dart';

/// A checkout command for the app-level order bloc.
sealed class OrderEvent extends Equatable {
  const OrderEvent();

  @override
  List<Object?> get props => const [];
}

/// Starts or resumes checkout.
///
/// The first open mints the idempotency key. A later open keeps that key
/// and loads the total again. Ignored while a place is in flight.
final class OrderCheckoutOpened extends OrderEvent {
  /// Creates an open.
  const OrderCheckoutOpened();
}

/// Leaves Checkout.
///
/// A settled session discards the key immediately. A close while place is
/// in flight keeps the key until that call finishes.
final class OrderCheckoutClosed extends OrderEvent {
  /// Creates a close.
  const OrderCheckoutClosed();
}

/// Reloads `get_cart_total` and keeps the current key.
///
/// The page sends this after it refetches the cart. Ignored when checkout
/// is not open, and ignored while a place is in flight.
final class OrderTotalReloadRequested extends OrderEvent {
  /// Creates a total reload.
  const OrderTotalReloadRequested();
}

/// Places the current cart with [expectedTotalPiasters].
///
/// Normal Place order and the uncertain retry use this same event. The
/// bloc does not refuse an empty cart or a zero total.
final class OrderPlaceRequested extends OrderEvent {
  /// Creates a place for [expectedTotalPiasters].
  const OrderPlaceRequested(this.expectedTotalPiasters);

  /// Total the caller last loaded, in piasters.
  final int expectedTotalPiasters;

  @override
  List<Object?> get props => [expectedTotalPiasters];
}

/// Clears checkout after sign-out.
///
/// Unlike [OrderCheckoutClosed], this discards the key even when a place
/// is in flight.
final class OrderResetRequested extends OrderEvent {
  /// Creates a reset.
  const OrderResetRequested();
}
