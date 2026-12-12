import 'package:boson/features/catalog/domain/catalog_id.dart';

/// Filters applied to a product list.
///
/// Category, from-price, and availability are the milestone 3b set. A later
/// milestone can add a minimum rating on this value. An empty value sends no
/// price predicate and no availability predicate.
///
/// Throws [ArgumentError] when [categoryId] is not a uuid, a price is
/// negative, or the minimum is above the maximum. Those are caller bugs.
final class CatalogFilters {
  /// Creates filters. Use [empty] when nothing is selected.
  factory CatalogFilters({
    String? categoryId,
    int? minPricePiasters,
    int? maxPricePiasters,
    bool inStockOnly = false,
  }) {
    final id = categoryId;
    if (id != null && !isCatalogId(id)) {
      throw ArgumentError.value(
        id,
        'categoryId',
        'Category id must be a uuid.',
      );
    }
    final minimum = minPricePiasters;
    if (minimum != null && minimum < 0) {
      throw ArgumentError.value(
        minimum,
        'minPricePiasters',
        'Minimum price cannot be negative.',
      );
    }
    final maximum = maxPricePiasters;
    if (maximum != null && maximum < 0) {
      throw ArgumentError.value(
        maximum,
        'maxPricePiasters',
        'Maximum price cannot be negative.',
      );
    }
    if (minimum != null && maximum != null && minimum > maximum) {
      throw ArgumentError('Minimum price cannot be above the maximum price.');
    }
    return CatalogFilters._(
      categoryId: id,
      minPricePiasters: minimum,
      maxPricePiasters: maximum,
      inStockOnly: inStockOnly,
    );
  }

  const CatalogFilters._({
    this.categoryId,
    this.minPricePiasters,
    this.maxPricePiasters,
    this.inStockOnly = false,
  });

  /// No category, no price bounds, and availability left unset.
  static const empty = CatalogFilters._();

  /// Category to keep, or null when the list is not filtered by category.
  ///
  /// A route slug is a separate constraint. The repository uses the route
  /// category when the query has one.
  final String? categoryId;

  /// Inclusive lower bound on `min_price_piasters`, or null for no bound.
  final int? minPricePiasters;

  /// Inclusive upper bound on `min_price_piasters`, or null for no bound.
  final int? maxPricePiasters;

  /// When true, only rows with `in_stock` are returned.
  ///
  /// False sends no availability predicate, so out-of-stock products stay.
  final bool inStockOnly;

  @override
  bool operator ==(Object other) {
    return other is CatalogFilters &&
        other.categoryId == categoryId &&
        other.minPricePiasters == minPricePiasters &&
        other.maxPricePiasters == maxPricePiasters &&
        other.inStockOnly == inStockOnly;
  }

  @override
  int get hashCode =>
      Object.hash(categoryId, minPricePiasters, maxPricePiasters, inStockOnly);
}
