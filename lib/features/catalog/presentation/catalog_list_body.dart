import 'package:boson/core/error/failure.dart';
import 'package:boson/features/catalog/domain/catalog_filters.dart';
import 'package:boson/features/catalog/domain/entities/category.dart';
import 'package:boson/features/catalog/domain/entities/product_listing.dart';
import 'package:boson/features/catalog/domain/product_list_sort.dart';
import 'package:boson/features/catalog/presentation/bloc/product_list_state.dart';

/// What a list footer is doing while the rows stay on screen.
enum CatalogPageFooter {
  /// No extra row. The next page has not been asked for.
  none,

  /// The next page is in flight.
  loading,

  /// The next page failed. The rows above stay.
  failed,
}

/// The rows and request a catalog screen can paint.
///
/// Initial loading and a first-page failure are not a body. Those replace
/// the grid. Load more does not.
final class CatalogListBody {
  /// Creates a body from one loaded, empty, or load-more state.
  const CatalogListBody({
    required this.categories,
    required this.products,
    required this.categorySlug,
    required this.searchQuery,
    required this.filters,
    required this.sort,
    required this.hasMore,
    required this.generation,
    required this.footer,
    this.refreshing = false,
    this.refreshFailure,
  });

  /// Categories in insert order.
  final List<Category> categories;

  /// Listings already shown. Empty uses the empty message, not the grid.
  final List<ProductListing> products;

  /// Route slug, or null for Home and Search.
  final String? categorySlug;

  /// Committed search text.
  final String searchQuery;

  /// Applied filters.
  final CatalogFilters filters;

  /// Applied order.
  final ProductListSort sort;

  /// Another page exists.
  final bool hasMore;

  /// Generation of the request that produced these rows.
  final int generation;

  /// Footer under [products].
  final CatalogPageFooter footer;

  /// True while pull-to-refresh is in flight. The current rows stay.
  final bool refreshing;

  /// Last refresh failure, if the current rows or empty view stay.
  final Failure? refreshFailure;

  /// True only for a loaded page that still has more rows.
  ///
  /// Load-more loading and load-more failure keep the rows but do not ask
  /// for another page on their own. Retry is a separate action. Refresh
  /// also holds the next page until the first page settles.
  bool get canRequest =>
      !refreshing &&
      footer == CatalogPageFooter.none &&
      hasMore &&
      products.isNotEmpty;
}

/// The body for [state], or null when the screen should not keep the grid.
CatalogListBody? catalogListBody(ProductListState state) {
  return switch (state) {
    ProductListLoaded() => CatalogListBody(
      categories: state.categories,
      products: state.products,
      categorySlug: state.categorySlug,
      searchQuery: state.searchQuery,
      filters: state.filters,
      sort: state.sort,
      hasMore: state.hasMore,
      generation: state.generation,
      footer: CatalogPageFooter.none,
      refreshing: state.refreshing,
      refreshFailure: state.refreshFailure,
    ),
    ProductListEmpty() => CatalogListBody(
      categories: state.categories,
      products: const [],
      categorySlug: state.categorySlug,
      searchQuery: state.searchQuery,
      filters: state.filters,
      sort: state.sort,
      hasMore: false,
      generation: state.generation,
      footer: CatalogPageFooter.none,
      refreshing: state.refreshing,
      refreshFailure: state.refreshFailure,
    ),
    ProductListLoadingMore() => CatalogListBody(
      categories: state.categories,
      products: state.products,
      categorySlug: state.categorySlug,
      searchQuery: state.searchQuery,
      filters: state.filters,
      sort: state.sort,
      hasMore: state.hasMore,
      generation: state.generation,
      footer: CatalogPageFooter.loading,
    ),
    ProductListLoadMoreFailure() => CatalogListBody(
      categories: state.categories,
      products: state.products,
      categorySlug: state.categorySlug,
      searchQuery: state.searchQuery,
      filters: state.filters,
      sort: state.sort,
      hasMore: state.hasMore,
      generation: state.generation,
      footer: CatalogPageFooter.failed,
      refreshing: state.refreshing,
      refreshFailure: state.refreshFailure,
    ),
    _ => null,
  };
}
