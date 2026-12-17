import 'package:boson/features/cart/domain/entities/cart_line.dart';

/// Reads one `get_cart` line.
///
/// Throws [FormatException] when a field has the wrong shape. The message
/// is the field name, not the row. Id text uses the catalog uuid shape:
/// 8-4-4-4-12 hex, either case, with no version nibble. A present
/// `thumbnail_path` uses the catalog relative-key rule.
CartLine parseCartLine(Map<String, dynamic> row) {
  return CartLine(
    id: _requiredId(row, 'id'),
    createdAt: _parseCreatedAt(row),
    variantId: _requiredId(row, 'variant_id'),
    productId: _requiredId(row, 'product_id'),
    quantity: _quantity(row),
    unitPricePiasters: _positiveInt(row, 'unit_price_piasters'),
    name: _requiredString(row, 'name'),
    color: _optionalAxis(row, 'color'),
    storageOrSize: _optionalAxis(row, 'storage_or_size'),
    thumbnailPath: _optionalRelativePath(row, 'thumbnail_path'),
    stock: _nonNegativeInt(row, 'stock'),
    isAvailable: _requiredBool(row, 'is_available'),
    isShort: _requiredBool(row, 'is_short'),
  );
}

/// 8-4-4-4-12 hex, either case. Same shape as the catalog id check.
bool _isLineId(String value) => _lineId.hasMatch(value);

final RegExp _lineId = RegExp(
  '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\$',
  caseSensitive: false,
);

String _requiredId(Map<String, dynamic> row, String field) {
  final value = _requiredString(row, field);
  if (!_isLineId(value)) {
    throw FormatException(field);
  }
  return value;
}

String _requiredString(Map<String, dynamic> row, String field) {
  final value = row[field];
  if (value is! String || value.isEmpty) {
    throw FormatException(field);
  }
  return value;
}

String? _optionalString(Map<String, dynamic> row, String field) {
  final value = row[field];
  if (value == null) {
    return null;
  }
  if (value is! String) {
    throw FormatException(field);
  }
  return value;
}

String? _optionalAxis(Map<String, dynamic> row, String field) {
  final value = _optionalString(row, field);
  if (value != null && value.trim().isEmpty) {
    throw FormatException(field);
  }
  return value;
}

int _positiveInt(Map<String, dynamic> row, String field) {
  final value = row[field];
  if (value is! int || value <= 0) {
    throw FormatException(field);
  }
  return value;
}

int _quantity(Map<String, dynamic> row) {
  final value = row['quantity'];
  if (value is! int || value < 1 || value > 10) {
    throw const FormatException('quantity');
  }
  return value;
}

int _nonNegativeInt(Map<String, dynamic> row, String field) {
  final value = row[field];
  if (value is! int || value < 0) {
    throw FormatException(field);
  }
  return value;
}

bool _requiredBool(Map<String, dynamic> row, String field) {
  final value = row[field];
  if (value is! bool) {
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
  return _relativePath(value, field);
}

String _relativePath(Object? value, String field) {
  if (value is! String) {
    throw FormatException(field);
  }
  final trimmed = value.trim();
  if (trimmed.isEmpty || trimmed.startsWith('/') || trimmed.contains('://')) {
    throw FormatException(field);
  }
  return trimmed;
}
