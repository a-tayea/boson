import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/catalog/domain/entities/category.dart';
import 'package:boson/features/catalog/domain/entities/product.dart';
import 'package:boson/features/catalog/domain/entities/product_listing.dart';
import 'package:boson/features/catalog/domain/entities/product_variant_listing.dart';
import 'package:boson/features/catalog/domain/product_list_query.dart';

/// Public catalog reads, mapped to [Result].
///
/// Implementations catch database exceptions at this boundary. Image fields
/// stay relative storage keys.
abstract interface class CatalogRepository {
  /// Categories in insert order (`created_at`, then `id`).
  Future<Result<List<Category>>> getCategories();

  /// Listings for [query].
  ///
  /// Reads `product_listing` only. A category id that matches nothing is an
  /// empty list. [ProductListQuery.namePattern] is applied as given; this
  /// method does not trim or escape the search text.
  Future<Result<List<ProductListing>>> getProducts(ProductListQuery query);

  /// One active product and its active variants.
  ///
  /// A missing product, an inactive product, and a malformed id are
  /// [NotFoundFailure]. Inactive rows are hidden by row security, so they
  /// look the same as a missing id.
  Future<Result<Product>> getProductDetails(String id);

  /// Visible listings for [ids].
  ///
  /// Reads `product_listing` only. An empty [ids] list returns an empty
  /// list and does not query. Unknown or inactive ids are omitted; that is
  /// success, not [NotFoundFailure]. Result order follows the source, not
  /// [ids]. The caller restores any required order.
  Future<Result<List<ProductListing>>> getListingsByIds(List<String> ids);

  /// Visible variants for [ids], including the product name.
  ///
  /// Reads `product_variants` with the product name embedded. An empty
  /// [ids] list returns an empty list and does not query. Unknown or
  /// inactive ids are omitted; that is success, not [NotFoundFailure].
  /// Result order follows the source, not [ids]. The caller restores any
  /// required order.
  Future<Result<List<ProductVariantListing>>> getVariantsByIds(
    List<String> ids,
  );
}
