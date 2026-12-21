import 'package:boson/core/error/failure.dart';
import 'package:boson/features/catalog/domain/catalog_filters.dart';
import 'package:boson/features/catalog/domain/entities/category.dart';
import 'package:boson/features/catalog/domain/entities/product_listing.dart';
import 'package:boson/features/catalog/domain/product_list_sort.dart';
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

/// The first page for the current request is in flight.
///
/// The previous list is not kept. [generation] is the request this load
/// belongs to. A newer replacement has a higher generation.
final class ProductListLoading extends ProductListState {
  /// Creates the loading state for [generation].
  const ProductListLoading({this.generation = 0});

  /// Generation of the request in flight.
  final int generation;

  @override
  List<Object?> get props => [generation];
}

/// Categories and a non-empty page.
final class ProductListLoaded extends ProductListState {
  /// Creates a loaded list for [categorySlug], or for Home when it is null.
  const ProductListLoaded({
    required this.categories,
    required this.products,
    required this.categorySlug,
    this.searchQuery = '',
    this.filters = CatalogFilters.empty,
    this.sort = ProductListSort.newest,
    this.hasMore = false,
    this.generation = 0,
    this.refreshing = false,
    this.refreshFailure,
  });

  /// Categories in insert order.
  final List<Category> categories;

  /// Listings kept for this request. Empty results use [ProductListEmpty].
  final List<ProductListing> products;

  /// Slug that was requested, or null for Home and Search.
  final String? categorySlug;

  /// Committed search text, already trimmed.
  final String searchQuery;

  /// Applied filters. The route slug is [categorySlug], not this category.
  final CatalogFilters filters;

  /// Applied order.
  final ProductListSort sort;

  /// Another page exists. The extra fetched row was not kept.
  final bool hasMore;

  /// Generation of the request that produced this page.
  final int generation;

  /// True while pull-to-refresh is in flight. The current rows stay.
  final bool refreshing;

  /// Last refresh failure, if the current rows are still on screen.
  final Failure? refreshFailure;

  @override
  List<Object?> get props => [
    categories,
    products,
    categorySlug,
    searchQuery,
    filters,
    sort,
    hasMore,
    generation,
    refreshing,
    refreshFailure,
  ];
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
    this.searchQuery = '',
    this.filters = CatalogFilters.empty,
    this.sort = ProductListSort.newest,
    this.generation = 0,
    this.refreshing = false,
    this.refreshFailure,
  });

  /// Categories in insert order. Empty when the table itself is empty.
  final List<Category> categories;

  /// Slug that was requested, or null for Home and Search.
  final String? categorySlug;

  /// Committed search text, already trimmed.
  final String searchQuery;

  /// Applied filters.
  final CatalogFilters filters;

  /// Applied order.
  final ProductListSort sort;

  /// Generation of the request that produced this empty page.
  final int generation;

  /// True while pull-to-refresh is in flight. The empty view stays.
  final bool refreshing;

  /// Last refresh failure, if the empty view is still on screen.
  final Failure? refreshFailure;

  @override
  List<Object?> get props => [
    categories,
    categorySlug,
    searchQuery,
    filters,
    sort,
    generation,
    refreshing,
    refreshFailure,
  ];
}

/// The latest first-page load failed. Retry repeats the stored request.
final class ProductListFailure extends ProductListState {
  /// Creates a failure for [failure] and the request that was in flight.
  const ProductListFailure(
    this.failure, {
    required this.categorySlug,
    this.searchQuery = '',
    this.filters = CatalogFilters.empty,
    this.sort = ProductListSort.newest,
    this.generation = 0,
  });

  /// Typed failure from the use case.
  final Failure failure;

  /// Slug to repeat, or null for Home and Search.
  final String? categorySlug;

  /// Search text to repeat.
  final String searchQuery;

  /// Filters to repeat.
  final CatalogFilters filters;

  /// Sort to repeat.
  final ProductListSort sort;

  /// Generation of the request that failed.
  final int generation;

  @override
  List<Object?> get props => [
    failure,
    categorySlug,
    searchQuery,
    filters,
    sort,
    generation,
  ];
}

/// The next page is in flight. [products] is the list already shown.
final class ProductListLoadingMore extends ProductListState {
  /// Creates the load-more state for the list already on screen.
  const ProductListLoadingMore({
    required this.categories,
    required this.products,
    required this.categorySlug,
    required this.searchQuery,
    required this.filters,
    required this.sort,
    required this.hasMore,
    required this.generation,
  });

  /// Categories in insert order.
  final List<Category> categories;

  /// Listings already shown. The next page is not in here yet.
  final List<ProductListing> products;

  /// Slug of this list, or null for Home and Search.
  final String? categorySlug;

  /// Committed search text.
  final String searchQuery;

  /// Applied filters.
  final CatalogFilters filters;

  /// Applied order.
  final ProductListSort sort;

  /// True while this page is still expected to exist.
  final bool hasMore;

  /// Generation captured when this page started. A replacement moves it.
  final int generation;

  @override
  List<Object?> get props => [
    categories,
    products,
    categorySlug,
    searchQuery,
    filters,
    sort,
    hasMore,
    generation,
  ];
}

/// The next page failed. [products] is the list already shown.
final class ProductListLoadMoreFailure extends ProductListState {
  /// Creates a load-more failure that keeps [products].
  const ProductListLoadMoreFailure(
    this.failure, {
    required this.categories,
    required this.products,
    required this.categorySlug,
    required this.searchQuery,
    required this.filters,
    required this.sort,
    required this.hasMore,
    required this.generation,
    this.refreshing = false,
    this.refreshFailure,
  });

  /// Typed failure from the use case.
  final Failure failure;

  /// Categories in insert order.
  final List<Category> categories;

  /// Listings already shown.
  final List<ProductListing> products;

  /// Slug of this list, or null for Home and Search.
  final String? categorySlug;

  /// Committed search text.
  final String searchQuery;

  /// Applied filters.
  final CatalogFilters filters;

  /// Applied order.
  final ProductListSort sort;

  /// True when another try of this page is still allowed.
  final bool hasMore;

  /// Generation captured when this page started.
  final int generation;

  /// True while pull-to-refresh is in flight. The current rows stay.
  final bool refreshing;

  /// Last refresh failure, if the current rows are still on screen.
  final Failure? refreshFailure;

  @override
  List<Object?> get props => [
    failure,
    categories,
    products,
    categorySlug,
    searchQuery,
    filters,
    sort,
    hasMore,
    generation,
    refreshing,
    refreshFailure,
  ];
}
