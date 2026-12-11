/// PostgREST reads for the public catalog.
///
/// Methods return decoded rows and let client exceptions propagate. The
/// repository maps those exceptions and turns rows into entities.
abstract interface class CatalogRemoteDataSource {
  /// Category rows ordered by `created_at`, then `id`.
  Future<List<Map<String, dynamic>>> fetchCategories();

  /// Listing rows for one newest-first read.
  ///
  /// A null [limit] returns every matching row and does not apply [offset].
  /// [categoryId] null means no category predicate.
  Future<List<Map<String, dynamic>>> fetchListings({
    String? categoryId,
    int? limit,
    required int offset,
  });

  /// The product row with embedded variants, or null when none is visible.
  Future<Map<String, dynamic>?> fetchProduct(String id);
}
