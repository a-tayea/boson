import 'package:boson/features/catalog/domain/catalog_id.dart';

/// Filters applied to a product list.
///
/// Category, from-price, availability, and minimum rating make up the catalog
/// list filters. An empty value sends no price predicate, no availability
/// predicate, and no rating predicate.
///
/// Throws [ArgumentError] when [categoryId] is not a uuid, a price is
/// negative, the minimum is above the maximum, or [minRating] is not 3 or 4.
/// Those are caller bugs.
final class CatalogFilters {
  /// Creates filters. Use [empty] when nothing is selected.
  factory CatalogFilters({
    String? categoryId,
    int? minPricePiasters,
    int? maxPricePiasters,
    bool inStockOnly = false,
    int? minRating,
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
    final rating = minRating;
    if (rating != null && rating != 3 && rating != 4) {
      throw ArgumentError.value(
        rating,
        'minRating',
        'Minimum rating must be 3 or 4.',
      );
    }
    return CatalogFilters._(
      categoryId: id,
      minPricePiasters: minimum,
      maxPricePiasters: maximum,
      inStockOnly: inStockOnly,
      minRating: rating,
    );
  }

  const CatalogFilters._({
    this.categoryId,
    this.minPricePiasters,
    this.maxPricePiasters,
    this.inStockOnly = false,
    this.minRating,
  });

  /// No category, no price bounds, availability left unset, and no minimum
  /// rating.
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

  /// Inclusive minimum `rating_avg`, or null for no rating predicate.
  ///
  /// Allowed values are 3 and 4. A set value excludes unrated products,
  /// because `rating_avg` is null.
  final int? minRating;

  @override
  bool operator ==(Object other) {
    return other is CatalogFilters &&
        other.categoryId == categoryId &&
        other.minPricePiasters == minPricePiasters &&
        other.maxPricePiasters == maxPricePiasters &&
        other.inStockOnly == inStockOnly &&
        other.minRating == minRating;
  }

  @override
  int get hashCode => Object.hash(
    categoryId,
    minPricePiasters,
    maxPricePiasters,
    inStockOnly,
    minRating,
  );
}
