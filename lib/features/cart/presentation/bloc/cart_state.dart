import 'package:boson/core/error/failure.dart';
import 'package:boson/features/cart/domain/entities/cart_line.dart';
import 'package:equatable/equatable.dart';

/// What the cart can show.
sealed class CartState extends Equatable {
  const CartState();

  @override
  List<Object?> get props => const [];
}

/// No successful load in this session.
final class CartInitial extends CartState {
  /// Creates the signed-out state.
  const CartInitial();
}

/// The first `get_cart` for this auth entry is in flight.
///
/// No lines are shown. An add waits. A set or a remove is ignored.
final class CartLoading extends CartState {
  /// Creates the loading state.
  const CartLoading();
}

/// The first `get_cart` failed.
///
/// This is the full-screen error. Held adds stay held until a retry succeeds.
final class CartLoadFailure extends CartState {
  /// Creates a load failure for [failure].
  const CartLoadFailure(this.failure);

  /// Typed failure from `get_cart`.
  final Failure failure;

  @override
  List<Object?> get props => [failure];
}

/// A confirmed snapshot and the cart the screen shows.
///
/// [confirmed] is the last successful server cart, or the in-memory guest
/// cart. [displayed] is that snapshot plus the in-flight write and the
/// pending queue. [failure] is the banner failure. While
/// [awaitingReconciliation] is set, [failure] is the failed refresh and
/// further edits are ignored.
final class CartReady extends CartState {
  /// Creates a ready cart.
  const CartReady({
    required this.confirmed,
    required this.displayed,
    this.failure,
    this.awaitingReconciliation = false,
    this.isGuest = false,
    this.isSyncing = false,
    this.persistFailed = false,
    this.mergeFailed = false,
    this.localClearFailed = false,
    this.itemsWereAdjusted = false,
    this.needsLocalClear = false,
    this.guestLineCapReached = false,
  });

  /// Last successful server snapshot, or the in-memory guest cart.
  final List<CartLine> confirmed;

  /// Snapshot plus queued writes.
  final List<CartLine> displayed;

  /// Banner failure, or null when the cart is reconciled and clean.
  final Failure? failure;

  /// True when a mutation and its follow-up `get_cart` both failed.
  ///
  /// The queue is kept and is not sent until a retry `get_cart` succeeds.
  final bool awaitingReconciliation;

  /// True while the guest source is active.
  final bool isGuest;

  /// True while auth-entry flush or merge is in flight.
  ///
  /// Guest mutations are ignored. The guest lines may still be shown.
  final bool isSyncing;

  /// True when a guest persist failed and Retry should rewrite it.
  final bool persistFailed;

  /// True when merge failed. Controls stay disabled until Retry.
  final bool mergeFailed;

  /// True when merge succeeded and clearing local storage failed.
  ///
  /// Retry calls `clearGuestCart` only. The remote cart stays on screen.
  final bool localClearFailed;

  /// True when merge adjusted or removed at least one guest line.
  final bool itemsWereAdjusted;

  /// True while a post-sign-out leftover clear is still owed.
  ///
  /// Add, quantity, and remove stay blocked until that clear succeeds, even
  /// when [persistFailed] is also true.
  final bool needsLocalClear;

  /// True when a 51st distinct guest line was refused.
  ///
  /// Existing lines stay. This is not a persist failure.
  final bool guestLineCapReached;

  @override
  List<Object?> get props => [
    confirmed,
    displayed,
    failure,
    awaitingReconciliation,
    isGuest,
    isSyncing,
    persistFailed,
    mergeFailed,
    localClearFailed,
    itemsWereAdjusted,
    needsLocalClear,
    guestLineCapReached,
  ];
}
