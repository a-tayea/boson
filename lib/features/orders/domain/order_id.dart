/// Uuid text form used for order ids.
///
/// Same shape as the catalog id check: 8-4-4-4-12 hex, either case.
/// A details id that fails this is not found.
bool isOrderId(String value) => _orderId.hasMatch(value);

final RegExp _orderId = RegExp(
  '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\$',
  caseSensitive: false,
);
