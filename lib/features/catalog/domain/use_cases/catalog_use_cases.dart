import 'package:boson/core/error/result.dart';
import 'package:boson/features/catalog/domain/entities/category.dart';
import 'package:boson/features/catalog/domain/entities/product.dart';
import 'package:boson/features/catalog/domain/entities/product_listing.dart';
import 'package:boson/features/catalog/domain/entities/product_variant_listing.dart';
import 'package:boson/features/catalog/domain/ilike_pattern.dart';
import 'package:boson/features/catalog/domain/product_list_query.dart';
import 'package:boson/features/catalog/domain/repositories/catalog_repository.dart';

/// Loads categories in insert order.
///
/// Forwards to [CatalogRepository]. The bloc calls this instead of Supabase.
final class GetCategories {
  /// Creates a use case that calls [repository].
  const GetCategories(this._repository);

  final CatalogRepository _repository;

  /// Returns the repository result.
  Future<Result<List<Category>>> call() => _repository.getCategories();
}

/// Loads one page of the product listing.
///
/// Trims [ProductListQuery.searchText] and applies the two-character rule
/// here, so a widget cannot skip it. Shorter text still loads the list and
/// sends no name pattern. Two or more characters send a contains pattern
/// with `\`, `%`, and `_` escaped.
final class GetProducts {
  /// Creates a use case that calls [repository].
  const GetProducts(this._repository);

  final CatalogRepository _repository;

  /// Returns the repository result for [query] after search normalization.
  Future<Result<List<ProductListing>>> call(ProductListQuery query) {
    final trimmed = query.searchText.trim();
    final namePattern = trimmed.length < 2 ? null : '%${escapeIlike(trimmed)}%';
    return _repository.getProducts(
      ProductListQuery(
        categoryId: query.categoryId,
        limit: query.limit,
        offset: query.offset,
        searchText: trimmed,
        namePattern: namePattern,
        filters: query.filters,
        sort: query.sort,
      ),
    );
  }
}

/// Loads one product and its active variants.
///
/// Forwards to [CatalogRepository].
final class GetProductDetails {
  /// Creates a use case that calls [repository].
  const GetProductDetails(this._repository);

  final CatalogRepository _repository;

  /// Returns the repository result for [id].
  Future<Result<Product>> call(String id) => _repository.getProductDetails(id);
}

/// Loads visible listings for a set of product ids.
///
/// Forwards to [CatalogRepository]. Empty input, omitted missing ids, and
/// source order are repository rules. The caller restores any required
/// order.
final class GetListingsByIds {
  /// Creates a use case that calls [repository].
  const GetListingsByIds(this._repository);

  final CatalogRepository _repository;

  /// Returns the repository result for [ids].
  Future<Result<List<ProductListing>>> call(List<String> ids) {
    return _repository.getListingsByIds(ids);
  }
}

/// Loads visible variants for a set of variant ids, including product name.
///
/// Forwards to [CatalogRepository]. Empty input, omitted missing ids, and
/// source order are repository rules. The caller restores any required
/// order.
final class GetVariantsByIds {
  /// Creates a use case that calls [repository].
  const GetVariantsByIds(this._repository);

  final CatalogRepository _repository;

  /// Returns the repository result for [ids].
  Future<Result<List<ProductVariantListing>>> call(List<String> ids) {
    return _repository.getVariantsByIds(ids);
  }
}
