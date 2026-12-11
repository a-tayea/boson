import 'package:boson/core/error/result.dart';
import 'package:boson/features/catalog/domain/entities/category.dart';
import 'package:boson/features/catalog/domain/entities/product.dart';
import 'package:boson/features/catalog/domain/entities/product_listing.dart';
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

/// Loads a newest-first product listing.
///
/// Forwards [query]. Search trimming belongs in this use case, so a widget
/// cannot skip the two-character rule. That rule arrives with search, when
/// [query] grows a search string.
final class GetProducts {
  /// Creates a use case that calls [repository].
  const GetProducts(this._repository);

  final CatalogRepository _repository;

  /// Returns the repository result for [query].
  Future<Result<List<ProductListing>>> call(ProductListQuery query) {
    return _repository.getProducts(query);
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
