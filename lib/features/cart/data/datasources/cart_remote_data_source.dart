/// PostgREST cart calls.
///
/// Methods return decoded payloads and let client exceptions propagate. The
/// repository maps those exceptions and turns rows into entities.
abstract interface class CartRemoteDataSource {
  /// The `get_cart` snapshot, in server order.
  Future<List<Map<String, dynamic>>> fetchCart();

  /// `set_cart_quantity` for [variantId] at an absolute [quantity].
  Future<List<Map<String, dynamic>>> setQuantity({
    required String variantId,
    required int quantity,
  });

  /// `remove_cart_item` for [variantId].
  Future<List<Map<String, dynamic>>> removeItem({required String variantId});

  /// `merge_guest_cart` for [items].
  ///
  /// Each item is `{variant_id, qty}`. The result is the decoded
  /// `{cart, adjusted, removed}` object.
  Future<Map<String, dynamic>> mergeGuestCart(List<Map<String, dynamic>> items);
}
