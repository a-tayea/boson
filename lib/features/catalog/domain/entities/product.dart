import 'package:boson/features/catalog/domain/entities/collection_equality.dart';
import 'package:boson/features/catalog/domain/entities/product_rating.dart';
import 'package:boson/features/catalog/domain/entities/product_variant.dart';

/// An active product and the active variants loaded with it.
///
/// `is_active` is omitted. Row security only returns active products, and
/// inactive variants are already absent from [variants].
final class Product {
  /// Creates a product. [specs] keeps the key order of the JSON object.
  const Product({
    required this.id,
    required this.categoryId,
    required this.name,
    required this.description,
    required this.specs,
    required this.rating,
    required this.createdAt,
    required this.variants,
  });

  /// Product id.
  final String id;

  /// Category id.
  final String categoryId;

  /// Product name.
  final String name;

  /// Product description, or null when the column is null.
  final String? description;

  /// Specification labels, or null when the column is null.
  ///
  /// An empty map is a stored empty object, which is not the same as null.
  final Map<String, String>? specs;

  /// Seeded rating summary.
  final ProductRating rating;

  /// Insert time, in UTC.
  final DateTime createdAt;

  /// Active variants. Empty when the product has none.
  final List<ProductVariant> variants;

  @override
  bool operator ==(Object other) {
    return other is Product &&
        other.id == id &&
        other.categoryId == categoryId &&
        other.name == name &&
        other.description == description &&
        stringMapsEqual(other.specs, specs) &&
        other.rating == rating &&
        other.createdAt == createdAt &&
        listsEqual(other.variants, variants);
  }

  @override
  int get hashCode => Object.hash(
    id,
    categoryId,
    name,
    description,
    stringMapHash(specs),
    rating,
    createdAt,
    Object.hashAll(variants),
  );
}
