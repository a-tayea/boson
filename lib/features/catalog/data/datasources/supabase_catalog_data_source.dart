import 'package:boson/features/catalog/data/datasources/catalog_remote_data_source.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Reads the catalog through PostgREST.
///
/// `order` in postgrest 2.9 defaults to descending. Ascending columns pass
/// `ascending: true`, including the `id` tie-break (`ORDER BY created_at
/// DESC, id` is ascending id).
final class SupabaseCatalogDataSource implements CatalogRemoteDataSource {
  /// [client] is the client created during bootstrap.
  const SupabaseCatalogDataSource(this._client);

  final SupabaseClient _client;

  static const _listingColumns =
      'id, category_id, name, description, created_at, rating_avg, '
      'rating_count, min_price_piasters, in_stock, thumbnail_path';

  static const _productColumns =
      'id, category_id, name, description, specs, rating_avg, rating_count, '
      'created_at, product_variants(id, product_id, color, storage_or_size, '
      'price_piasters, stock, thumbnail_path, image_paths)';

  @override
  Future<List<Map<String, dynamic>>> fetchCategories() {
    return _client
        .from('categories')
        .select('id, name, slug, created_at')
        .order('created_at', ascending: true)
        .order('id', ascending: true);
  }

  @override
  Future<List<Map<String, dynamic>>> fetchListings({
    String? categoryId,
    int? limit,
    required int offset,
  }) {
    // `eq` stays before `order`. After `order` the builder is a transform
    // builder and no longer has `eq`.
    final selected = _client.from('product_listing').select(_listingColumns);
    final filtered = categoryId == null
        ? selected
        : selected.eq('category_id', categoryId);
    var page = filtered
        .order('created_at', ascending: false)
        .order('id', ascending: true);
    if (limit != null) {
      page = page.range(offset, offset + limit - 1);
    }
    return page;
  }

  @override
  Future<Map<String, dynamic>?> fetchProduct(String id) {
    return _client
        .from('products')
        .select(_productColumns)
        .eq('id', id)
        .order(
          'price_piasters',
          referencedTable: 'product_variants',
          ascending: true,
        )
        .order('id', referencedTable: 'product_variants', ascending: true)
        .maybeSingle();
  }
}
