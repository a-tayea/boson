/// Reads `product_id` from a `wishlist_items` row.
///
/// Throws [FormatException] when the column has the wrong shape. The message
/// is the column name, not the row. Id text uses the 8-4-4-4-12 hex shape,
/// either case.
String parseWishlistProductId(Map<String, dynamic> row) {
  return _requiredId(row, 'product_id');
}

/// 8-4-4-4-12 hex, either case. Same shape as the catalog id check.
bool _isWishlistProductId(String value) => _wishlistProductId.hasMatch(value);

final RegExp _wishlistProductId = RegExp(
  '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\$',
  caseSensitive: false,
);

String _requiredId(Map<String, dynamic> row, String field) {
  final value = row[field];
  if (value is! String || !_isWishlistProductId(value)) {
    throw FormatException(field);
  }
  return value;
}
