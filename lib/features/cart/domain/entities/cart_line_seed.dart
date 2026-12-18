/// Display fields for a line the confirmed cart does not contain yet.
///
/// The product route supplies these. The bloc does not import the catalog.
/// A confirmed snapshot replaces the seed.
final class CartLineSeed {
  /// Creates a seed. [thumbnailPath] is a relative storage key, or null.
  /// Prices stay in piasters.
  const CartLineSeed({
    required this.productId,
    required this.unitPricePiasters,
    required this.name,
    required this.color,
    required this.storageOrSize,
    required this.thumbnailPath,
    required this.stock,
  });

  /// Product id.
  final String productId;

  /// Unit price in piasters. Greater than zero.
  final int unitPricePiasters;

  /// Product name.
  final String name;

  /// Color label, or null when the product has no color axis.
  final String? color;

  /// Storage or size label, or null when that axis is absent.
  final String? storageOrSize;

  /// Relative thumbnail key, or null.
  final String? thumbnailPath;

  /// Units available. Used to mark a queued line short before the snapshot.
  final int stock;

  @override
  bool operator ==(Object other) {
    return other is CartLineSeed &&
        other.productId == productId &&
        other.unitPricePiasters == unitPricePiasters &&
        other.name == name &&
        other.color == color &&
        other.storageOrSize == storageOrSize &&
        other.thumbnailPath == thumbnailPath &&
        other.stock == stock;
  }

  @override
  int get hashCode => Object.hash(
    productId,
    unitPricePiasters,
    name,
    color,
    storageOrSize,
    thumbnailPath,
    stock,
  );
}
