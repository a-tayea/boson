import 'package:boson/features/catalog/domain/entities/collection_equality.dart';

/// One active variant of a product.
///
/// [color] and [storageOrSize] are null when that axis is absent. A
/// no-option product has both null. A color-only product has a null size.
/// [thumbnailPath] is the `thumbnail_path` column. [imagePaths] is
/// `image_paths`, ordered, and may be empty. The first path is the hero.
final class ProductVariant {
  /// Creates a variant. Image fields are relative storage keys.
  const ProductVariant({
    required this.id,
    required this.productId,
    required this.color,
    required this.storageOrSize,
    required this.pricePiasters,
    required this.stock,
    required this.thumbnailPath,
    required this.imagePaths,
  });

  /// Variant id.
  final String id;

  /// Product this variant belongs to.
  final String productId;

  /// Color label, or null when the product has no color axis.
  final String? color;

  /// Storage or size label, or null when that axis is absent.
  final String? storageOrSize;

  /// Unit price in piasters. Greater than zero.
  final int pricePiasters;

  /// Units available. Zero is out of stock.
  final int stock;

  /// Relative thumbnail key, or null when the column is null.
  final String? thumbnailPath;

  /// Relative image keys, in display order. Empty is allowed.
  final List<String> imagePaths;

  @override
  bool operator ==(Object other) {
    return other is ProductVariant &&
        other.id == id &&
        other.productId == productId &&
        other.color == color &&
        other.storageOrSize == storageOrSize &&
        other.pricePiasters == pricePiasters &&
        other.stock == stock &&
        other.thumbnailPath == thumbnailPath &&
        listsEqual(other.imagePaths, imagePaths);
  }

  @override
  int get hashCode => Object.hash(
    id,
    productId,
    color,
    storageOrSize,
    pricePiasters,
    stock,
    thumbnailPath,
    Object.hashAll(imagePaths),
  );
}
