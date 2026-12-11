/// Uuid text form used for catalog ids.
///
/// Same shape as the `merge_guest_cart` check: 8-4-4-4-12 hex, either case.
/// A product route that fails this is not found. A category filter that
/// fails it is a programming error, because those ids come from categories.
bool isCatalogId(String value) => _catalogId.hasMatch(value);

final RegExp _catalogId = RegExp(
  '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\$',
  caseSensitive: false,
);
