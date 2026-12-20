/// Order of a `product_listing` page.
///
/// Every order ends with `id` ascending.
enum ProductListSort {
  /// `created_at DESC, id`.
  newest,

  /// `min_price_piasters ASC, id`.
  priceAscending,

  /// `min_price_piasters DESC, id`.
  priceDescending,

  /// `rating_avg DESC NULLS LAST, id ASC`.
  rating,
}
