import 'package:equatable/equatable.dart';

/// A checkout, history, or details command for the app-level order bloc.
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

/// Loads the first page of order history.
///
/// Opening `/orders` sends this again. Ignored while checkout is open.
final class OrderListRequested extends OrderEvent {
  /// Creates a list load.
  const OrderListRequested();
}

/// Reloads the first page and replaces the current history.
///
/// Ignored while checkout is open.
final class OrderListRefreshRequested extends OrderEvent {
  /// Creates a list refresh.
  const OrderListRefreshRequested();
}

/// Loads the next history page.
///
/// Dropped while a page is already in flight, and dropped when no further
/// page exists.
final class OrderListLoadMore extends OrderEvent {
  /// Creates a load-more.
  const OrderListLoadMore();
}

/// Loads one order for `/orders/:id`.
///
/// Opening details sends this again. Ignored while checkout is open.
final class OrderDetailsRequested extends OrderEvent {
  /// Creates a details load for [orderId].
  const OrderDetailsRequested(this.orderId);

  /// Order uuid from the route.
  final String orderId;

  @override
  List<Object?> get props => [orderId];
}

/// Reloads the order currently on details.
///
/// Ignored while a cancel is in flight, so a refresh cannot hide a
/// cancellation that is about to commit.
final class OrderDetailsRefreshRequested extends OrderEvent {
  /// Creates a details refresh.
  const OrderDetailsRefreshRequested();
}

/// Cancels [orderId] while it is pending.
///
/// Droppable. Success reloads that order. A refresh does not discard this
/// result.
final class OrderCancelRequested extends OrderEvent {
  /// Creates a cancel for [orderId].
  const OrderCancelRequested(this.orderId);

  /// Order uuid to cancel.
  final String orderId;

  @override
  List<Object?> get props => [orderId];
}

/// Clears checkout and history after sign-out.
///
/// Unlike [OrderCheckoutClosed], this discards the key even when a place
/// is in flight. Late list, details, and cancel responses are dropped.
final class OrderResetRequested extends OrderEvent {
  /// Creates a reset.
  const OrderResetRequested();
}
