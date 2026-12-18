/// One line from `get_cart`.
///
/// [thumbnailPath] is the variant's `thumbnail_path`, a relative storage key
/// or null. Prices stay in piasters. [isAvailable] and [isShort] come from
/// the snapshot and are not derived from each other.
final class CartLine {
  /// Creates a cart line. [createdAt] is the line timestamp, in UTC.
  const CartLine({
    required this.id,
    required this.createdAt,
    required this.variantId,
    required this.productId,
    required this.quantity,
    required this.unitPricePiasters,
    required this.name,
    required this.color,
    required this.storageOrSize,
    required this.thumbnailPath,
    required this.stock,
    required this.isAvailable,
    required this.isShort,
  });

  /// Cart item id.
  final String id;

  /// Insert time of the line, in UTC. The snapshot orders by this, then [id].
  final DateTime createdAt;

  /// Variant id.
  final String variantId;

  /// Product id.
  final String productId;

  /// Units on the line. From 1 through 10.
  final int quantity;

  /// Current unit price in piasters. Greater than zero.
  final int unitPricePiasters;

  /// Product name.
  final String name;

  /// Color label, or null when the product has no color axis.
  final String? color;

  /// Storage or size label, or null when that axis is absent.
  final String? storageOrSize;

  /// Relative thumbnail key, or null when the column is null.
  final String? thumbnailPath;

  /// Units available. Zero is out of stock.
  final int stock;

  /// False when the variant or its product is inactive.
  final bool isAvailable;

  /// True when [stock] is below [quantity].
  final bool isShort;

  @override
  bool operator ==(Object other) {
    return other is CartLine &&
        other.id == id &&
        other.createdAt == createdAt &&
        other.variantId == variantId &&
        other.productId == productId &&
        other.quantity == quantity &&
        other.unitPricePiasters == unitPricePiasters &&
        other.name == name &&
        other.color == color &&
        other.storageOrSize == storageOrSize &&
        other.thumbnailPath == thumbnailPath &&
        other.stock == stock &&
        other.isAvailable == isAvailable &&
        other.isShort == isShort;
  }

  @override
  int get hashCode => Object.hash(
    id,
    createdAt,
    variantId,
    productId,
    quantity,
    unitPricePiasters,
    name,
    color,
    storageOrSize,
    thumbnailPath,
    stock,
    isAvailable,
    isShort,
  );
}
