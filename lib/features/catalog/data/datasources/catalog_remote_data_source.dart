import 'package:boson/features/catalog/domain/product_list_sort.dart';

/// PostgREST reads for the public catalog.
///
/// Methods return decoded rows and let client exceptions propagate. The
/// repository maps those exceptions and turns rows into entities.
abstract interface class CatalogRemoteDataSource {
  /// Category rows ordered by `created_at`, then `id`.
  Future<List<Map<String, dynamic>>> fetchCategories();

  /// Listing rows for one read.
  ///
  /// A null [limit] returns every matching row and does not apply [offset].
  /// [categoryId] null means no category predicate. [namePattern] null means
  /// no name predicate. Price bounds are inclusive and null means that side
  /// is open. [inStockOnly] false means no availability predicate.
  /// [minRating] null means no rating predicate. A set value is an inclusive
  /// `rating_avg` lower bound and excludes unrated rows.
  Future<List<Map<String, dynamic>>> fetchListings({
    String? categoryId,
    String? namePattern,
    int? minPricePiasters,
    int? maxPricePiasters,
    bool inStockOnly = false,
    int? minRating,
    ProductListSort sort = ProductListSort.newest,
    int? limit,
    required int offset,
  });

  /// The product row with embedded variants, or null when none is visible.
  Future<Map<String, dynamic>?> fetchProduct(String id);

  /// Listing rows whose ids are in [ids].
  ///
  /// Unknown or inactive ids are absent. Result order is not the order of
  /// [ids]. Callers must not pass an empty list; PostgREST `in.()` is not a
  /// valid empty-set query.
  Future<List<Map<String, dynamic>>> fetchListingsByIds(List<String> ids);

  /// Variant rows whose ids are in [ids], with the product name embedded.
  ///
  /// Unknown or inactive ids are absent. Result order is not the order of
  /// [ids]. Callers must not pass an empty list; PostgREST `in.()` is not a
  /// valid empty-set query.
  Future<List<Map<String, dynamic>>> fetchVariantsByIds(List<String> ids);
}
