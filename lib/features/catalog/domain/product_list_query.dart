import 'package:boson/features/catalog/domain/catalog_filters.dart';
import 'package:boson/features/catalog/domain/catalog_id.dart';
import 'package:boson/features/catalog/domain/product_list_sort.dart';

/// What one product-list read should load.
///
/// A null [limit] asks for the whole result. A null [categoryId] means the
/// route did not choose a category; [filters] may still name one. [searchText]
/// is the committed query. [namePattern] is the finished `ILIKE` pattern, or
/// null when the name is not filtered. The products use case trims
/// [searchText] and fills [namePattern].
final class ProductListQuery {
  /// Creates a list query.
  ///
  /// Throws [ArgumentError] when [offset] is negative, [limit] is below 1,
  /// [offset] is set without a [limit], or [categoryId] is not a uuid.
  /// Those are caller bugs. A uuid that matches no category is an empty
  /// list from the query, not an error here. [filters] validates its own
  /// fields.
  ProductListQuery({
    this.categoryId,
    this.limit,
    this.offset = 0,
    this.searchText = '',
    this.namePattern,
    this.filters = CatalogFilters.empty,
    this.sort = ProductListSort.newest,
  }) {
    if (offset < 0) {
      throw ArgumentError.value(offset, 'offset', 'Offset cannot be negative.');
    }
    final rowLimit = limit;
    if (rowLimit != null && rowLimit < 1) {
      throw ArgumentError.value(rowLimit, 'limit', 'Limit must be at least 1.');
    }
    if (rowLimit == null && offset != 0) {
      throw ArgumentError('Offset requires a limit.');
    }
    final id = categoryId;
    if (id != null && !isCatalogId(id)) {
      throw ArgumentError.value(
        id,
        'categoryId',
        'Category id must be a uuid.',
      );
    }
  }

  /// Route category to keep, or null when the route did not choose one.
  final String? categoryId;

  /// Maximum rows, or null for the whole result.
  final int? limit;

  /// Rows to skip. Zero when [limit] is null.
  final int offset;

  /// Committed search text. Empty when the list is not searching.
  final String searchText;

  /// `ILIKE` pattern, or null when the name is not filtered.
  ///
  /// This is applied as given. Escaping and the two-character rule belong
  /// to the products use case, so a direct repository call cannot invent them.
  final String? namePattern;

  /// Price, availability, minimum rating, and an optional filter category.
  final CatalogFilters filters;

  /// Row order. The `id` tie-break is applied by the data source.
  final ProductListSort sort;

  @override
  bool operator ==(Object other) {
    return other is ProductListQuery &&
        other.categoryId == categoryId &&
        other.limit == limit &&
        other.offset == offset &&
        other.searchText == searchText &&
        other.namePattern == namePattern &&
        other.filters == filters &&
        other.sort == sort;
  }

  @override
  int get hashCode => Object.hash(
    categoryId,
    limit,
    offset,
    searchText,
    namePattern,
    filters,
    sort,
  );
}
