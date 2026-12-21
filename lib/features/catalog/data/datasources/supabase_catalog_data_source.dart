import 'package:boson/features/catalog/data/datasources/catalog_remote_data_source.dart';
import 'package:boson/features/catalog/domain/product_list_sort.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Reads the catalog through PostgREST.
///
/// `order` in postgrest 2.9 defaults to descending. Ascending columns pass
/// `ascending: true`, including the `id` tie-break (`ORDER BY created_at
/// DESC, id` is ascending id). Rating order is `rating_avg DESC NULLS LAST`,
/// then `id` ascending.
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

  static const _variantListingColumns =
      'id, product_id, color, storage_or_size, price_piasters, stock, '
      'thumbnail_path, image_paths, products(name)';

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
    String? namePattern,
    int? minPricePiasters,
    int? maxPricePiasters,
    bool inStockOnly = false,
    int? minRating,
    ProductListSort sort = ProductListSort.newest,
    int? limit,
    required int offset,
  }) {
    // Filters stay before `order`. After `order` the builder is a transform
    // builder and no longer has `eq`.
    var filtered = _client.from('product_listing').select(_listingColumns);
    if (categoryId != null) {
      filtered = filtered.eq('category_id', categoryId);
    }
    if (namePattern != null) {
      filtered = filtered.ilike('name', namePattern);
    }
    if (minPricePiasters != null) {
      filtered = filtered.gte('min_price_piasters', minPricePiasters);
    }
    if (maxPricePiasters != null) {
      filtered = filtered.lte('min_price_piasters', maxPricePiasters);
    }
    if (inStockOnly) {
      filtered = filtered.eq('in_stock', true);
    }
    if (minRating != null) {
      filtered = filtered.gte('rating_avg', minRating);
    }
    final ordered = switch (sort) {
      ProductListSort.newest =>
        filtered
            .order('created_at', ascending: false)
            .order('id', ascending: true),
      ProductListSort.priceAscending =>
        filtered
            .order('min_price_piasters', ascending: true)
            .order('id', ascending: true),
      ProductListSort.priceDescending =>
        filtered
            .order('min_price_piasters', ascending: false)
            .order('id', ascending: true),
      ProductListSort.rating =>
        filtered
            .order('rating_avg', ascending: false, nullsFirst: false)
            .order('id', ascending: true),
    };
    if (limit == null) {
      return ordered;
    }
    return ordered.range(offset, offset + limit - 1);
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

  @override
  Future<List<Map<String, dynamic>>> fetchListingsByIds(List<String> ids) {
    // `inFilter` does not preserve [ids] order. The caller restores order.
    return _client
        .from('product_listing')
        .select(_listingColumns)
        .inFilter('id', ids);
  }

  @override
  Future<List<Map<String, dynamic>>> fetchVariantsByIds(List<String> ids) {
    // `inFilter` does not preserve [ids] order. The caller restores order.
    // `products` is many-to-one, so PostgREST returns an object or null.
    return _client
        .from('product_variants')
        .select(_variantListingColumns)
        .inFilter('id', ids);
  }
}
