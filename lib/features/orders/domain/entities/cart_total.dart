/// Server breakdown from `get_cart_total`.
///
/// Amounts stay in piasters. An empty or missing cart is all zeros.
final class CartTotal {
  /// Creates a cart total. [total] is [subtotal] plus [shipping].
  const CartTotal({
    required this.subtotal,
    required this.shipping,
    required this.total,
  });

  /// Sum of cart lines at the current price, including unavailable lines.
  final int subtotal;

  /// Flat shipping fee in piasters. Zero when the cart has no lines.
  final int shipping;

  /// Payable amount in piasters.
  final int total;

  @override
  bool operator ==(Object other) {
    return other is CartTotal &&
        other.subtotal == subtotal &&
        other.shipping == shipping &&
        other.total == total;
  }

  @override
  int get hashCode => Object.hash(subtotal, shipping, total);
}
