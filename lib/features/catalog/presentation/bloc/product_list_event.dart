import 'package:boson/features/catalog/domain/catalog_filters.dart';
import 'package:boson/features/catalog/domain/product_list_sort.dart';
import 'package:equatable/equatable.dart';

/// A catalog list command.
sealed class ProductListEvent extends Equatable {
  const ProductListEvent();

  @override
  List<Object?> get props => const [];
}

/// Loads categories and the first page.
///
/// A null [categorySlug] is Home and clears the search text, the filters,
/// and the sort. A slug is the category route and keeps those.
final class ProductListRequested extends ProductListEvent {
  /// Creates a load for [categorySlug], or for Home when null.
  const ProductListRequested({this.categorySlug});

  /// Category route slug, or null for Home.
  final String? categorySlug;

  @override
  List<Object?> get props => [categorySlug];
}

/// Repeats the failed request.
///
/// An initial failure reloads the first page with the query, filters, and
/// sort stored on that failure. A load-more failure retries the next page.
final class ProductListRetried extends ProductListEvent {
  /// Creates a retry.
  const ProductListRetried();
}

/// Reloads the first page and keeps the current list or empty view.
///
/// Uses the stored slug, search text, filters, and sort. Does not clear
/// Home or Search query state. Accepted from a loaded, empty, load-more,
/// or load-more-failure list. A refresh during load-more drops that page.
final class ProductListRefreshRequested extends ProductListEvent {
  /// Creates a refresh.
  const ProductListRefreshRequested();
}

/// Commits a new search string.
///
/// The trimmed text is stored when this event is delivered. The handler then
/// waits 350ms when that text has two or more characters before its own
/// reload. A later replacement moves the generation and skips that reload.
/// The replacement loads the text stored here.
final class ProductListSearchChanged extends ProductListEvent {
  /// Creates a search for [query].
  const ProductListSearchChanged(this.query, {this.seenGeneration});

  /// Raw field text. The bloc trims it.
  final String query;

  /// Optional generation captured by a caller. The handler stamps its own
  /// when this is null.
  final int? seenGeneration;

  @override
  List<Object?> get props => [query, seenGeneration];
}

/// Replaces the active filters and reloads the first page.
///
/// The search text, the sort, and the route slug stay.
final class ProductListFiltersChanged extends ProductListEvent {
  /// Creates a filter change.
  const ProductListFiltersChanged(this.filters);

  /// Filters to apply. The sheet sends the applied value, not a drag.
  final CatalogFilters filters;

  @override
  List<Object?> get props => [filters];
}

/// Clears category, price, availability, and minimum rating.
///
/// The search text, the sort, and the route slug stay.
final class ProductListFiltersCleared extends ProductListEvent {
  /// Creates a clear.
  const ProductListFiltersCleared();
}

/// Replaces the sort and reloads the first page.
///
/// Ignored on Home, which stays newest. The same sort again does nothing,
/// so it does not cancel a search that is still waiting.
final class ProductListSortChanged extends ProductListEvent {
  /// Creates a sort change.
  const ProductListSortChanged(this.sort);

  /// Order to apply.
  final ProductListSort sort;

  @override
  List<Object?> get props => [sort];
}

/// Appends the next page.
///
/// Dropped while a load more is already running, and dropped when no further
/// page exists.
final class ProductListLoadMore extends ProductListEvent {
  /// Creates a load-more.
  const ProductListLoadMore();
}
