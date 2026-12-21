/// Most distinct variants a guest cart can hold.
///
/// Same cap `merge_guest_cart` enforces on the payload array.
const int guestCartDistinctLineCap = 50;

/// One stored guest-cart line: a variant id and a quantity.
///
/// Display fields are not stored. Guest hydration loads those later from
/// the catalog. [qty] is from 1 through 10.
final class GuestCartItem {
  /// Creates a guest-cart item.
  const GuestCartItem({required this.variantId, required this.qty});

  /// Variant id.
  final String variantId;

  /// Units on the line. From 1 through 10.
  final int qty;

  @override
  bool operator ==(Object other) {
    return other is GuestCartItem &&
        other.variantId == variantId &&
        other.qty == qty;
  }

  @override
  int get hashCode => Object.hash(variantId, qty);
}
