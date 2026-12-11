import 'package:boson/features/catalog/domain/catalog_id.dart';

/// What the newest-first product list should load.
///
/// A null [limit] asks for the whole result and is the milestone 3a read.
/// Task 6 adds search, filters, and sort on this value. A null [categoryId]
/// means no category predicate.
final class ProductListQuery {
  /// Creates a list query.
  ///
  /// Throws [ArgumentError] when [offset] is negative, [limit] is below 1,
  /// [offset] is set without a [limit], or [categoryId] is not a uuid.
  /// Those are caller bugs. A uuid that matches no category is an empty
  /// list from the query, not an error here.
  ProductListQuery({this.categoryId, this.limit, this.offset = 0}) {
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

  /// Category to keep, or null for every category.
  final String? categoryId;

  /// Maximum rows, or null for the whole result.
  final int? limit;

  /// Rows to skip. Zero when [limit] is null.
  final int offset;

  @override
  bool operator ==(Object other) {
    return other is ProductListQuery &&
        other.categoryId == categoryId &&
        other.limit == limit &&
        other.offset == offset;
  }

  @override
  int get hashCode => Object.hash(categoryId, limit, offset);
}
