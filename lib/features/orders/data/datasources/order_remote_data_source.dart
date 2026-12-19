/// PostgREST order calls.
///
/// Methods return decoded rows and let client exceptions propagate. The
/// repository maps those exceptions and turns rows into entities.
abstract interface class OrderRemoteDataSource {
  /// The single `get_cart_total` row.
  Future<Map<String, dynamic>> fetchCartTotal();

  /// `create_order_from_cart` for [expectedTotalPiasters] and
  /// [idempotencyKey]. Returns the order uuid.
  Future<String> placeOrder({
    required int expectedTotalPiasters,
    required String idempotencyKey,
  });

  /// The order row with embedded snapshot items, or null when none is
  /// visible.
  Future<Map<String, dynamic>?> fetchOrderDetails(String id);

  /// One page of order rows with embedded snapshot items.
  ///
  /// Rows are `created_at DESC`, then `id ASC`. [offset] and [limit] are
  /// the PostgREST window.
  Future<List<Map<String, dynamic>>> fetchOrders({
    required int offset,
    required int limit,
  });

  /// `cancel_order` for [id].
  Future<void> cancelOrder(String id);
}
