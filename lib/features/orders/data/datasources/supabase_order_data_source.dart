import 'package:boson/features/orders/data/datasources/order_remote_data_source.dart';
import 'package:boson/features/orders/domain/order_id.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Checkout totals, placement, history, details, and cancel through PostgREST.
///
/// [client] is the client created during bootstrap. This is the only place
/// that calls the order RPCs or selects `orders`. List and details omit
/// `idempotency_key` and `user_id`. History is `created_at DESC`, then
/// `id ASC`.
final class SupabaseOrderDataSource implements OrderRemoteDataSource {
  /// Creates a data source for [client].
  const SupabaseOrderDataSource(this._client);

  final SupabaseClient _client;

  static const _orderColumns =
      'id, order_number, status, payment_method, payment_status, '
      'shipping_fee_piasters, subtotal_piasters, total_piasters, '
      'address_snapshot, phone_snapshot, full_name_snapshot, created_at, '
      'order_items(id, variant_id, quantity, unit_price_piasters, '
      'name_snapshot, color_snapshot, size_snapshot, image_snapshot)';

  @override
  Future<Map<String, dynamic>> fetchCartTotal() async {
    final response = await _client.rpc<dynamic>('get_cart_total');
    return decodeCartTotal(response);
  }

  @override
  Future<String> placeOrder({
    required int expectedTotalPiasters,
    required String idempotencyKey,
  }) async {
    final response = await _client.rpc<dynamic>(
      'create_order_from_cart',
      params: {
        'p_expected_total_piasters': expectedTotalPiasters,
        'p_idempotency_key': idempotencyKey,
      },
    );
    return decodeOrderId(response);
  }

  @override
  Future<Map<String, dynamic>?> fetchOrderDetails(String id) {
    return _client
        .from('orders')
        .select(_orderColumns)
        .eq('id', id)
        .order('id', referencedTable: 'order_items', ascending: true)
        .maybeSingle();
  }

  @override
  Future<List<Map<String, dynamic>>> fetchOrders({
    required int offset,
    required int limit,
  }) {
    return _client
        .from('orders')
        .select(_orderColumns)
        .order('created_at', ascending: false)
        .order('id', ascending: true)
        .order('id', referencedTable: 'order_items', ascending: true)
        .range(offset, offset + limit - 1);
  }

  @override
  Future<void> cancelOrder(String id) {
    return _client.rpc<void>('cancel_order', params: {'p_order_id': id});
  }
}

/// Turns a decoded `get_cart_total` payload into the single totals row.
///
/// [value] is the JSON `SupabaseClient.rpc` already decoded. PostgREST
/// returns a one-element array. A bare object, an empty list, extra rows,
/// or a non-object element throws [FormatException].
Map<String, dynamic> decodeCartTotal(Object? value) {
  if (value is! List || value.length != 1) {
    throw const FormatException('cart_total');
  }
  final item = value.first;
  if (item is! Map) {
    throw const FormatException('cart_total');
  }
  return _stringKeyMap(item, 'cart_total');
}

/// Turns a decoded `create_order_from_cart` payload into an order uuid.
///
/// [value] is the JSON `SupabaseClient.rpc` already decoded. A non-string
/// or a value that is not an order id throws [FormatException].
String decodeOrderId(Object? value) {
  if (value is! String || !isOrderId(value)) {
    throw const FormatException('id');
  }
  return value;
}

Map<String, dynamic> _stringKeyMap(Map<dynamic, dynamic> value, String field) {
  final row = <String, dynamic>{};
  for (final entry in value.entries) {
    final key = entry.key;
    if (key is! String) {
      throw FormatException(field);
    }
    row[key] = entry.value;
  }
  return row;
}
