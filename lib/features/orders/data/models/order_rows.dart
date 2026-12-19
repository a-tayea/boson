import 'package:boson/features/orders/domain/entities/cart_total.dart';
import 'package:boson/features/orders/domain/entities/order.dart';
import 'package:boson/features/orders/domain/entities/order_item.dart';
import 'package:boson/features/orders/domain/order_id.dart';

const _statuses = {'pending', 'confirmed', 'shipped', 'delivered', 'cancelled'};
const _paymentStatuses = {'pending', 'paid', 'failed'};

/// Reads one `get_cart_total` row.
///
/// Throws [FormatException] when a field has the wrong shape. The message
/// is the field name, not the row. Empty-cart zeros are valid.
CartTotal parseCartTotal(Map<String, dynamic> row) {
  final subtotal = _nonNegativeInt(row, 'subtotal');
  final shipping = _nonNegativeInt(row, 'shipping');
  final total = _nonNegativeInt(row, 'total');
  if (total != subtotal + shipping) {
    throw const FormatException('total');
  }
  return CartTotal(subtotal: subtotal, shipping: shipping, total: total);
}

/// Reads an `orders` row and its embedded `order_items`.
///
/// Throws [FormatException] when a column, the address snapshot, or an item
/// has the wrong shape. Display fields come from snapshots.
Order parseOrder(Map<String, dynamic> row) {
  final address = _parseAddress(row['address_snapshot']);
  final shipping = _nonNegativeInt(row, 'shipping_fee_piasters');
  final subtotal = _positiveInt(row, 'subtotal_piasters');
  final total = _requiredInt(row, 'total_piasters');
  if (total != subtotal + shipping) {
    throw const FormatException('total_piasters');
  }
  return Order(
    id: _requiredId(row, 'id'),
    orderNumber: _positiveInt(row, 'order_number'),
    status: _oneOf(row, 'status', _statuses),
    paymentMethod: _exact(row, 'payment_method', 'cod'),
    paymentStatus: _oneOf(row, 'payment_status', _paymentStatuses),
    shippingFeePiasters: shipping,
    subtotalPiasters: subtotal,
    totalPiasters: total,
    addressLine: address.line,
    city: address.city,
    area: address.area,
    phoneSnapshot: _requiredNonBlank(row, 'phone_snapshot'),
    fullNameSnapshot: _optionalNonBlank(row, 'full_name_snapshot'),
    createdAt: _parseCreatedAt(row),
    items: _parseItems(row['order_items']),
  );
}

/// Reads one `order_items` row.
///
/// Throws [FormatException] when a column has the wrong shape. `color`,
/// `size`, and `image` snapshots may be null. A blank optional snapshot is
/// rejected.
OrderItem parseOrderItem(Map<String, dynamic> row) {
  return OrderItem(
    id: _requiredId(row, 'id'),
    variantId: _requiredId(row, 'variant_id'),
    quantity: _positiveInt(row, 'quantity'),
    unitPricePiasters: _positiveInt(row, 'unit_price_piasters'),
    nameSnapshot: _requiredNonBlank(row, 'name_snapshot'),
    colorSnapshot: _optionalNonBlank(row, 'color_snapshot'),
    sizeSnapshot: _optionalNonBlank(row, 'size_snapshot'),
    imageSnapshot: _optionalRelativePath(row, 'image_snapshot'),
  );
}

({String line, String city, String? area}) _parseAddress(Object? value) {
  if (value is! Map) {
    throw const FormatException('address_snapshot');
  }
  final row = _stringKeyMap(value, 'address_snapshot');
  return (
    line: _requiredNonBlank(row, 'line'),
    city: _requiredNonBlank(row, 'city'),
    area: _optionalNonBlank(row, 'area'),
  );
}

List<OrderItem> _parseItems(Object? value) {
  if (value is! List) {
    throw const FormatException('order_items');
  }
  final items = <OrderItem>[];
  for (final item in value) {
    if (item is! Map) {
      throw const FormatException('order_items');
    }
    items.add(parseOrderItem(_stringKeyMap(item, 'order_items')));
  }
  return List.unmodifiable(items);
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

String _requiredId(Map<String, dynamic> row, String field) {
  final value = row[field];
  if (value is! String || !isOrderId(value)) {
    throw FormatException(field);
  }
  return value;
}

String _requiredNonBlank(Map<String, dynamic> row, String field) {
  final value = row[field];
  if (value is! String || value.trim().isEmpty) {
    throw FormatException(field);
  }
  return value;
}

String? _optionalNonBlank(Map<String, dynamic> row, String field) {
  final value = row[field];
  if (value == null) {
    return null;
  }
  if (value is! String || value.trim().isEmpty) {
    throw FormatException(field);
  }
  return value;
}

String _oneOf(Map<String, dynamic> row, String field, Set<String> allowed) {
  final value = row[field];
  if (value is! String || !allowed.contains(value)) {
    throw FormatException(field);
  }
  return value;
}

String _exact(Map<String, dynamic> row, String field, String expected) {
  final value = row[field];
  if (value != expected) {
    throw FormatException(field);
  }
  return expected;
}

int _requiredInt(Map<String, dynamic> row, String field) {
  final value = row[field];
  if (value is! int) {
    throw FormatException(field);
  }
  return value;
}

int _positiveInt(Map<String, dynamic> row, String field) {
  final value = _requiredInt(row, field);
  if (value <= 0) {
    throw FormatException(field);
  }
  return value;
}

int _nonNegativeInt(Map<String, dynamic> row, String field) {
  final value = _requiredInt(row, field);
  if (value < 0) {
    throw FormatException(field);
  }
  return value;
}

/// A zoneless timestamp is local, so the instant would follow the machine.
/// `Z` and numeric offsets parse as UTC. `toUtc()` is not used.
DateTime _parseCreatedAt(Map<String, dynamic> row) {
  final value = row['created_at'];
  if (value is! String) {
    throw const FormatException('created_at');
  }
  final parsed = DateTime.tryParse(value);
  if (parsed == null || !parsed.isUtc) {
    throw const FormatException('created_at');
  }
  return parsed;
}

String? _optionalRelativePath(Map<String, dynamic> row, String field) {
  final value = row[field];
  if (value == null) {
    return null;
  }
  if (value is! String) {
    throw FormatException(field);
  }
  final trimmed = value.trim();
  if (trimmed.isEmpty || trimmed.startsWith('/') || trimmed.contains('://')) {
    throw FormatException(field);
  }
  return trimmed;
}
