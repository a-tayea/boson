import 'package:boson/features/cart/data/datasources/cart_remote_data_source.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Cart reads and writes through `get_cart`, `set_cart_quantity`, and
/// `remove_cart_item`.
///
/// [client] is the client created during bootstrap. This is the only place
/// that calls `rpc`. `merge_guest_cart` is not called here.
final class SupabaseCartDataSource implements CartRemoteDataSource {
  /// Creates a data source for [client].
  const SupabaseCartDataSource(this._client);

  final SupabaseClient _client;

  @override
  Future<List<Map<String, dynamic>>> fetchCart() async {
    final response = await _client.rpc<dynamic>('get_cart');
    return decodeCartSnapshot(response);
  }

  @override
  Future<List<Map<String, dynamic>>> setQuantity({
    required String variantId,
    required int quantity,
  }) async {
    final response = await _client.rpc<dynamic>(
      'set_cart_quantity',
      params: {'p_variant_id': variantId, 'p_quantity': quantity},
    );
    return decodeCartSnapshot(response);
  }

  @override
  Future<List<Map<String, dynamic>>> removeItem({
    required String variantId,
  }) async {
    final response = await _client.rpc<dynamic>(
      'remove_cart_item',
      params: {'p_variant_id': variantId},
    );
    return decodeCartSnapshot(response);
  }
}

/// Turns a decoded `get_cart` payload into row maps.
///
/// [value] is the JSON `SupabaseClient.rpc` already decoded. An empty list
/// is an empty cart. A non-list, or an element that is not a string-keyed
/// object, throws [FormatException].
List<Map<String, dynamic>> decodeCartSnapshot(Object? value) {
  if (value is! List) {
    throw const FormatException('cart');
  }
  final lines = <Map<String, dynamic>>[];
  for (final item in value) {
    if (item is! Map) {
      throw const FormatException('cart');
    }
    lines.add(_stringKeyMap(item));
  }
  return List.unmodifiable(lines);
}

Map<String, dynamic> _stringKeyMap(Map<dynamic, dynamic> value) {
  final row = <String, dynamic>{};
  for (final entry in value.entries) {
    final key = entry.key;
    if (key is! String) {
      throw const FormatException('cart');
    }
    row[key] = entry.value;
  }
  return row;
}
