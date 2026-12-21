import 'dart:convert';

import 'package:boson/features/cart/domain/entities/guest_cart_item.dart';

/// Result of reading a stored guest-cart payload.
///
/// [needsRepair] is true when the stored text was unusable or dropped
/// anything, so the source should persist [items] again.
final class GuestCartDecode {
  /// Creates a decode result.
  const GuestCartDecode({required this.items, required this.needsRepair});

  /// Usable items, in stored order after dropping bad elements.
  final List<GuestCartItem> items;

  /// True when storage should be rewritten with [items].
  final bool needsRepair;
}

/// Reads a stored guest-cart JSON string.
///
/// A missing value is an empty cart and does not need repair. Corrupt JSON,
/// a non-array, or a bad element does not throw. Bad elements are dropped
/// when the rest of the array is usable. Duplicate ids collapse to the
/// maximum quantity.
GuestCartDecode decodeGuestCartPayload(String? raw) {
  if (raw == null) {
    return const GuestCartDecode(items: [], needsRepair: false);
  }

  final Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } on FormatException {
    return const GuestCartDecode(items: [], needsRepair: true);
  }

  if (decoded is! List) {
    return const GuestCartDecode(items: [], needsRepair: true);
  }

  final items = <GuestCartItem>[];
  final indexById = <String, int>{};
  var needsRepair = false;

  for (final element in decoded) {
    final item = _tryParseItem(element);
    if (item == null) {
      needsRepair = true;
      continue;
    }
    final existing = indexById[item.variantId];
    if (existing == null) {
      indexById[item.variantId] = items.length;
      items.add(item);
      continue;
    }
    needsRepair = true;
    if (item.qty > items[existing].qty) {
      items[existing] = item;
    }
  }

  return GuestCartDecode(
    items: List<GuestCartItem>.unmodifiable(items),
    needsRepair: needsRepair,
  );
}

/// Encodes [items] as the stored guest-cart JSON string.
///
/// Duplicate ids collapse to the maximum quantity, keeping the first
/// position. Throws [ArgumentError] when an item is not a valid stored
/// line. Callers must pass already-capped quantities.
String encodeGuestCartPayload(List<GuestCartItem> items) {
  final normalized = normalizeGuestCartItems(items);
  return jsonEncode([
    for (final item in normalized)
      <String, Object>{'variant_id': item.variantId, 'qty': item.qty},
  ]);
}

/// Collapses duplicate ids and rejects a line that cannot be stored.
List<GuestCartItem> normalizeGuestCartItems(List<GuestCartItem> items) {
  final normalized = <GuestCartItem>[];
  final indexById = <String, int>{};
  for (final item in items) {
    if (!_isGuestCartId(item.variantId) || item.qty < 1 || item.qty > 10) {
      throw ArgumentError.value(item, 'items', 'invalid guest cart item');
    }
    final existing = indexById[item.variantId];
    if (existing == null) {
      indexById[item.variantId] = normalized.length;
      normalized.add(item);
      continue;
    }
    if (item.qty > normalized[existing].qty) {
      normalized[existing] = item;
    }
  }
  return List<GuestCartItem>.unmodifiable(normalized);
}

GuestCartItem? _tryParseItem(Object? element) {
  if (element is! Map) {
    return null;
  }
  final variantId = element['variant_id'];
  final qty = element['qty'];
  if (variantId is! String || !_isGuestCartId(variantId)) {
    return null;
  }
  if (qty is! int || qty < 1 || qty > 10) {
    return null;
  }
  return GuestCartItem(variantId: variantId, qty: qty);
}

/// 8-4-4-4-12 hex, either case. Same shape as the catalog id check.
bool isGuestCartVariantId(String value) => _guestCartId.hasMatch(value);

bool _isGuestCartId(String value) => isGuestCartVariantId(value);

final RegExp _guestCartId = RegExp(
  '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\$',
  caseSensitive: false,
);
