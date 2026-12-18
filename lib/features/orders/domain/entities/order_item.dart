/// One snapshot line on an order.
///
/// Display fields come from the order snapshots, not from a live variant.
/// [imageSnapshot] is a relative storage key or null.
final class OrderItem {
  /// Creates an order item. [quantity] is greater than zero.
  const OrderItem({
    required this.id,
    required this.variantId,
    required this.quantity,
    required this.unitPricePiasters,
    required this.nameSnapshot,
    required this.colorSnapshot,
    required this.sizeSnapshot,
    required this.imageSnapshot,
  });

  /// Order item id.
  final String id;

  /// Variant id stored with the line. History still loads if that variant
  /// is later deactivated.
  final String variantId;

  /// Units on the line. Greater than zero.
  final int quantity;

  /// Unit price in piasters at placement. Greater than zero.
  final int unitPricePiasters;

  /// Product name at placement.
  final String nameSnapshot;

  /// Color label at placement, or null when the variant had no color.
  final String? colorSnapshot;

  /// Storage or size label at placement, or null when that axis was absent.
  final String? sizeSnapshot;

  /// Relative thumbnail key at placement, or null when the column is null.
  final String? imageSnapshot;

  @override
  bool operator ==(Object other) {
    return other is OrderItem &&
        other.id == id &&
        other.variantId == variantId &&
        other.quantity == quantity &&
        other.unitPricePiasters == unitPricePiasters &&
        other.nameSnapshot == nameSnapshot &&
        other.colorSnapshot == colorSnapshot &&
        other.sizeSnapshot == sizeSnapshot &&
        other.imageSnapshot == imageSnapshot;
  }

  @override
  int get hashCode => Object.hash(
    id,
    variantId,
    quantity,
    unitPricePiasters,
    nameSnapshot,
    colorSnapshot,
    sizeSnapshot,
    imageSnapshot,
  );
}
