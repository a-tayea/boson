import 'package:boson/features/cart/data/datasources/cart_remote_data_source.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Cart reads and writes through `get_cart`, `set_cart_quantity`,
/// `remove_cart_item`, and `merge_guest_cart`.
///
/// [client] is the client created during bootstrap. This is the only place
/// that calls cart `rpc`.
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

  @override
  Future<Map<String, dynamic>> mergeGuestCart(
    List<Map<String, dynamic>> items,
  ) async {
    final response = await _client.rpc<dynamic>(
      'merge_guest_cart',
      params: {'p_items': items},
    );
    return decodeMergeGuestCart(response);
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
    lines.add(_stringKeyMap(item, 'cart'));
  }
  return List.unmodifiable(lines);
}

/// Turns a decoded `merge_guest_cart` payload into `{cart, adjusted, removed}`.
///
/// [value] is the JSON `SupabaseClient.rpc` already decoded. A non-object,
/// a missing key, or a list that is not string-keyed objects throws
/// [FormatException].
Map<String, dynamic> decodeMergeGuestCart(Object? value) {
  if (value is! Map) {
    throw const FormatException('merge');
  }
  final row = _stringKeyMap(value, 'merge');
  return <String, dynamic>{
    'cart': decodeCartSnapshot(row['cart']),
    'adjusted': _decodeObjectList(row['adjusted'], 'adjusted'),
    'removed': _decodeObjectList(row['removed'], 'removed'),
  };
}

List<Map<String, dynamic>> _decodeObjectList(Object? value, String field) {
  if (value is! List) {
    throw FormatException(field);
  }
  final rows = <Map<String, dynamic>>[];
  for (final item in value) {
    if (item is! Map) {
      throw FormatException(field);
    }
    rows.add(_stringKeyMap(item, field));
  }
  return List.unmodifiable(rows);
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
