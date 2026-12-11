import 'package:boson/features/catalog/domain/entities/product_rating.dart';

/// One row of `product_listing`.
///
/// List, search, and filters read this value. [thumbnailPath] is the view
/// column, copied from the cheapest active variant's `thumbnail_path`.
/// [minPricePiasters] and [inStock] come from that view, not from a client
/// fold over variants.
final class ProductListing {
  /// Creates a listing. [thumbnailPath] is a relative storage key, or null.
  const ProductListing({
    required this.id,
    required this.categoryId,
    required this.name,
    required this.description,
    required this.createdAt,
    required this.rating,
    required this.minPricePiasters,
    required this.inStock,
    required this.thumbnailPath,
  });

  /// Product id.
  final String id;

  /// Category id.
  final String categoryId;

  /// Product name.
  final String name;

  /// Product description, or null when the column is null.
  final String? description;

  /// Insert time, in UTC. Newest-first orders by this, then [id].
  final DateTime createdAt;

  /// Seeded rating summary.
  final ProductRating rating;

  /// Lowest active-variant price, in piasters.
  final int minPricePiasters;

  /// True when any active variant has stock.
  final bool inStock;

  /// Relative thumbnail key from the view, or null.
  final String? thumbnailPath;

  @override
  bool operator ==(Object other) {
    return other is ProductListing &&
        other.id == id &&
        other.categoryId == categoryId &&
        other.name == name &&
        other.description == description &&
        other.createdAt == createdAt &&
        other.rating == rating &&
        other.minPricePiasters == minPricePiasters &&
        other.inStock == inStock &&
        other.thumbnailPath == thumbnailPath;
  }

  @override
  int get hashCode => Object.hash(
    id,
    categoryId,
    name,
    description,
    createdAt,
    rating,
    minPricePiasters,
    inStock,
    thumbnailPath,
  );
}
