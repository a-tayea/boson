/// PostgREST wishlist reads and writes.
///
/// Methods return decoded rows and let client exceptions propagate. The
/// repository maps those exceptions and turns rows into product ids.
abstract interface class WishlistRemoteDataSource {
  /// `product_id` rows ordered by `created_at DESC`.
  ///
  /// RLS already limits the select to the current user.
  Future<List<Map<String, dynamic>>> fetchProductIds();

  /// Inserts [productId] for the current session user.
  ///
  /// A missing session throws before the insert. A duplicate primary key
  /// propagates so the repository can treat it as success.
  Future<void> insertItem({required String productId});

  /// Deletes [productId] for the current user.
  ///
  /// The delete includes a WHERE clause. Zero deleted rows is still success.
  Future<void> deleteItem({required String productId});
}
