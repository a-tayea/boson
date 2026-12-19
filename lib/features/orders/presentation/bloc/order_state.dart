import 'package:boson/core/error/failure.dart';
import 'package:boson/features/orders/domain/entities/cart_total.dart';
import 'package:boson/features/orders/domain/entities/order.dart';
import 'package:equatable/equatable.dart';

/// What checkout, history, or details can show.
///
/// These are sealed alternatives, not a combined object. Opening the list
/// or details loads again. The idempotency key lives only in the checkout
/// states.
sealed class OrderState extends Equatable {
  const OrderState();

  @override
  List<Object?> get props => const [];
}

/// No checkout session, list, or details.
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

/// The first history page is in flight.
final class OrderListLoading extends OrderState {
  /// Creates the list loading state.
  const OrderListLoading();
}

/// History loaded. An empty [orders] list is the empty state.
final class OrderListReady extends OrderState {
  /// Creates a ready history page.
  const OrderListReady({
    required this.orders,
    required this.hasMore,
    required this.generation,
    this.refreshing = false,
    this.loadingMore = false,
  });

  /// Snapshot orders loaded so far, newest first.
  final List<Order> orders;

  /// True when another page may exist.
  final bool hasMore;

  /// Bumped on every first-page load so a stale load-more is dropped.
  final int generation;

  /// True while pull-to-refresh is in flight.
  final bool refreshing;

  /// True while the next page is in flight.
  final bool loadingMore;

  @override
  List<Object?> get props => [
    orders,
    hasMore,
    generation,
    refreshing,
    loadingMore,
  ];
}

/// The next history page failed. Orders already loaded stay on screen.
final class OrderListLoadMoreFailure extends OrderState {
  /// Creates a load-more failure.
  const OrderListLoadMoreFailure({
    required this.orders,
    required this.hasMore,
    required this.generation,
    required this.failure,
  });

  /// Snapshot orders loaded so far.
  final List<Order> orders;

  /// True when another page may exist.
  final bool hasMore;

  /// Generation of the first-page load that owns this list.
  final int generation;

  /// Typed failure from `GetOrders`.
  final Failure failure;

  @override
  List<Object?> get props => [orders, hasMore, generation, failure];
}

/// The first history page failed.
final class OrderListFailure extends OrderState {
  /// Creates a list failure.
  const OrderListFailure(this.failure);

  /// Typed failure from `GetOrders`.
  final Failure failure;

  @override
  List<Object?> get props => [failure];
}

/// Details for [orderId] are in flight.
final class OrderDetailsLoading extends OrderState {
  /// Creates a details loading state.
  const OrderDetailsLoading(this.orderId);

  /// Order uuid from the route.
  final String orderId;

  @override
  List<Object?> get props => [orderId];
}

/// One order is on screen.
final class OrderDetailsReady extends OrderState {
  /// Creates ready details.
  const OrderDetailsReady({
    required this.order,
    this.cancelling = false,
    this.refreshing = false,
    this.cancelFailure,
  });

  /// Snapshot order.
  final Order order;

  /// True while `cancel_order` is in flight.
  final bool cancelling;

  /// True while pull-to-refresh is in flight.
  final bool refreshing;

  /// Last cancel failure, if the order is still on screen.
  final Failure? cancelFailure;

  @override
  List<Object?> get props => [order, cancelling, refreshing, cancelFailure];
}

/// The details id is missing, belongs to someone else, or is not a uuid.
final class OrderDetailsNotFound extends OrderState {
  /// Creates not-found for [orderId].
  const OrderDetailsNotFound(this.orderId);

  /// Route id that could not be loaded.
  final String orderId;

  @override
  List<Object?> get props => [orderId];
}

/// Details failed for a reason other than not found.
final class OrderDetailsFailure extends OrderState {
  /// Creates a details failure.
  const OrderDetailsFailure({required this.orderId, required this.failure});

  /// Order uuid from the route.
  final String orderId;

  /// Typed failure from `GetOrderDetails`.
  final Failure failure;

  @override
  List<Object?> get props => [orderId, failure];
}
