import 'package:boson/core/error/failure.dart';
import 'package:boson/features/catalog/domain/entities/category.dart';
import 'package:boson/features/catalog/domain/entities/product_listing.dart';
import 'package:equatable/equatable.dart';

/// What the catalog list screen can show.
sealed class ProductListState extends Equatable {
  const ProductListState();

  @override
  List<Object?> get props => const [];
}

/// No request has run yet.
///
/// Home and a category share one bloc, so the slug is not known here.
final class ProductListInitial extends ProductListState {
  /// Creates the idle state.
  const ProductListInitial();
}

/// The first load for the current request is in flight.
///
/// The previous list is not kept. Load-more keeps the list, and that state
/// arrives with search.
final class ProductListLoading extends ProductListState {
  /// Creates the loading state.
  const ProductListLoading();
}

/// Categories and a non-empty newest-first listing.
final class ProductListLoaded extends ProductListState {
  /// Creates a loaded list for [categorySlug], or for Home when it is null.
  const ProductListLoaded({
    required this.categories,
    required this.products,
    required this.categorySlug,
  });

  /// Categories in insert order.
  final List<Category> categories;

  /// Listings for this request. Empty results use [ProductListEmpty].
  final List<ProductListing> products;

  /// Slug that was requested, or null for Home.
  final String? categorySlug;

  @override
  List<Object?> get props => [categories, products, categorySlug];
}

/// Categories loaded and the product list is empty.
///
/// Also used when [categorySlug] matches no category. The product query is
/// skipped in that case, so a bad route does not show the whole catalog.
final class ProductListEmpty extends ProductListState {
  /// Creates an empty list for [categorySlug], or for Home when it is null.
  const ProductListEmpty({
    required this.categories,
    required this.categorySlug,
  });

  /// Categories in insert order. Empty when the table itself is empty.
  final List<Category> categories;

  /// Slug that was requested, or null for Home.
  final String? categorySlug;

  @override
  List<Object?> get props => [categories, categorySlug];
}

/// The latest load failed. Retry repeats [categorySlug].
final class ProductListFailure extends ProductListState {
  /// Creates a failure for [failure] and the slug that was requested.
  const ProductListFailure(this.failure, {required this.categorySlug});

  /// Typed failure from the use case.
  final Failure failure;

  /// Slug to repeat, or null for Home.
  final String? categorySlug;

  @override
  List<Object?> get props => [failure, categorySlug];
}
