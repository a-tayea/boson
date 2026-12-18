/// PostgREST cart calls.
///
/// Methods return decoded lines and let client exceptions propagate. The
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
}
