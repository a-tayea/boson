import 'package:boson/core/error/failure.dart';
import 'package:boson/features/orders/domain/entities/cart_total.dart';
import 'package:equatable/equatable.dart';

/// What checkout can show.
///
/// List and details states are not part of this checkout session. Task 6
/// opens with [OrderCheckoutOpened], leaves with [OrderCheckoutClosed],
/// and reloads the total after the cart refetch.
sealed class OrderState extends Equatable {
  const OrderState();

  @override
  List<Object?> get props => const [];
}

/// No checkout session.
final class OrderInitial extends OrderState {
  /// Creates the idle state.
  const OrderInitial();
}

/// `get_cart_total` is in flight.
///
/// [idempotencyKey] is the key minted when Checkout opened. [uncertain] is
/// true after a lost place response.
final class OrderCheckoutLoading extends OrderState {
  /// Creates a loading state for [idempotencyKey].
  const OrderCheckoutLoading({
    required this.idempotencyKey,
    this.uncertain = false,
  });

  /// Key for this checkout attempt.
  final String idempotencyKey;

  /// True when a previous place may have committed without a response.
  final bool uncertain;

  @override
  List<Object?> get props => [idempotencyKey, uncertain];
}

/// The server breakdown for this checkout.
final class OrderCheckoutReady extends OrderState {
  /// Creates a ready checkout.
  const OrderCheckoutReady({
    required this.idempotencyKey,
    required this.total,
    this.uncertain = false,
  });

  /// Key for this checkout attempt.
  final String idempotencyKey;

  /// Last successful `get_cart_total` breakdown.
  final CartTotal total;

  /// True when a previous place may have committed without a response.
  ///
  /// The page keeps the separate retry available while this is set, even
  /// when the refreshed cart is empty.
  final bool uncertain;

  @override
  List<Object?> get props => [idempotencyKey, total, uncertain];
}

/// `get_cart_total` failed.
///
/// [total] is the last successful breakdown, if any. The key is kept so a
/// retry load does not mint a new one.
final class OrderCheckoutLoadFailure extends OrderState {
  /// Creates a load failure.
  const OrderCheckoutLoadFailure({
    required this.idempotencyKey,
    required this.failure,
    this.total,
    this.uncertain = false,
  });

  /// Key for this checkout attempt.
  final String idempotencyKey;

  /// Typed failure from `GetCartTotal`.
  final Failure failure;

  /// Last successful breakdown, if any.
  final CartTotal? total;

  /// True when a previous place may have committed without a response.
  final bool uncertain;

  @override
  List<Object?> get props => [idempotencyKey, failure, total, uncertain];
}

/// `create_order_from_cart` is in flight.
final class OrderPlacing extends OrderState {
  /// Creates a placing state.
  const OrderPlacing({
    required this.idempotencyKey,
    this.total,
    this.uncertain = false,
  });

  /// Key sent with this place.
  final String idempotencyKey;

  /// Last successful breakdown, if any.
  final CartTotal? total;

  /// True when this place is a retry of a lost response.
  final bool uncertain;

  @override
  List<Object?> get props => [idempotencyKey, total, uncertain];
}

/// The server returned an order uuid.
///
/// The idempotency key is already discarded. The page replaces Checkout
/// with confirmation and reloads the cart.
final class OrderPlaceSuccess extends OrderState {
  /// Creates a success for [orderId].
  const OrderPlaceSuccess(this.orderId);

  /// Order uuid from `create_order_from_cart`.
  final String orderId;

  @override
  List<Object?> get props => [orderId];
}

/// Place failed and Checkout is still open.
///
/// [reloadCart] asks the page to refetch the cart. [reloadTotal] asks it
/// to reload `get_cart_total` after that. [uncertain] stays set after a
/// lost response so the separate retry can reuse [idempotencyKey].
final class OrderPlaceFailure extends OrderState {
  /// Creates a place failure.
  const OrderPlaceFailure({
    required this.idempotencyKey,
    required this.failure,
    this.total,
    this.uncertain = false,
    this.reloadCart = false,
    this.reloadTotal = false,
  });

  /// Key for this checkout attempt.
  final String idempotencyKey;

  /// Typed failure from `PlaceOrder`.
  final Failure failure;

  /// Last successful breakdown, if any.
  final CartTotal? total;

  /// True when this place may have committed without a response.
  final bool uncertain;

  /// True when the page should refetch the cart.
  final bool reloadCart;

  /// True when the page should reload the server total.
  final bool reloadTotal;

  @override
  List<Object?> get props => [
    idempotencyKey,
    failure,
    total,
    uncertain,
    reloadCart,
    reloadTotal,
  ];
}
