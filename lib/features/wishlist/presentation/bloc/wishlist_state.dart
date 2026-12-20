import 'package:boson/core/error/failure.dart';
import 'package:boson/features/catalog/domain/entities/product_listing.dart';
import 'package:equatable/equatable.dart';

/// Listing load for `/wishlist`, independent of the id set.
enum WishlistListStatus {
  /// The list has not been requested in this session.
  idle,

  /// Ordered ids or listings are in flight.
  loading,

  /// [WishlistReady.displayedProducts] matches the last successful list read.
  ready,

  /// The last list read failed. Ids stay so hearts remain correct.
  failure,
}

/// What the wishlist can show.
sealed class WishlistState extends Equatable {
  const WishlistState();

  /// True after the signed-in id load has succeeded.
  bool get idsReady => false;

  @override
  List<Object?> get props => const [];
}

/// No successful id load in this session.
final class WishlistInitial extends WishlistState {
  /// Creates the signed-out state.
  const WishlistInitial();
}

/// The first id load for this auth entry is in flight.
///
/// Hearts stay outline. A set waits until this load succeeds.
final class WishlistLoading extends WishlistState {
  /// Creates the loading state.
  const WishlistLoading();
}

/// The first id load failed.
///
/// Hearts stay tappable. A later set or list retry loads ids again.
/// [errorId] increments on every failed id load so a repeated [Failure]
/// still notifies a listener.
final class WishlistLoadFailure extends WishlistState {
  /// Creates a load failure for [failure].
  const WishlistLoadFailure(this.failure, {this.errorId = 0});

  /// Typed failure from the id load.
  final Failure failure;

  /// Increments on every failed id load.
  final int errorId;

  @override
  List<Object?> get props => [failure, errorId];
}

/// The in-memory wishlist after a successful id load.
///
/// [wishlistedIds] drives every heart. [orderedIds] is `created_at DESC`,
/// including ids missing from `product_listing`. [displayedProducts] is the
/// visible `/wishlist` list in that same order.
final class WishlistReady extends WishlistState {
  /// Creates a ready wishlist.
  const WishlistReady({
    required this.wishlistedIds,
    required this.orderedIds,
    required this.displayedProducts,
    required this.listStatus,
    this.listFailure,
    this.mutationFailure,
    this.mutationErrorId = 0,
  });

  /// Product ids whose hearts are filled.
  final Set<String> wishlistedIds;

  /// Saved ids in newest-first order, including omitted listings.
  final List<String> orderedIds;

  /// Listings currently shown on `/wishlist`.
  final List<ProductListing> displayedProducts;

  /// Status of the `/wishlist` listing read.
  final WishlistListStatus listStatus;

  /// Failure from the last list read, or null.
  final Failure? listFailure;

  /// Failure from the latest write of one product, or null.
  final Failure? mutationFailure;

  /// Increments on every latest-write failure so a repeated [Failure] still
  /// notifies a listener.
  final int mutationErrorId;

  @override
  bool get idsReady => true;

  @override
  List<Object?> get props => [
    wishlistedIds,
    orderedIds,
    displayedProducts,
    listStatus,
    listFailure,
    mutationFailure,
    mutationErrorId,
  ];
}
