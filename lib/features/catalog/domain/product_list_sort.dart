/// Order of a `product_listing` page.
///
/// Every order ends with `id` ascending. Rating order is milestone 8.
enum ProductListSort {
  /// `created_at DESC, id`.
  newest,

  /// `min_price_piasters ASC, id`.
  priceAscending,

  /// `min_price_piasters DESC, id`.
  priceDescending,
}
