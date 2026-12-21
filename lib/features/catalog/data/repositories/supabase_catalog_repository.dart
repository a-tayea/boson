import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/failure_mapper.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/catalog/data/datasources/catalog_remote_data_source.dart';
import 'package:boson/features/catalog/data/models/catalog_rows.dart';
import 'package:boson/features/catalog/domain/catalog_id.dart';
import 'package:boson/features/catalog/domain/entities/category.dart';
import 'package:boson/features/catalog/domain/entities/product.dart';
import 'package:boson/features/catalog/domain/entities/product_listing.dart';
import 'package:boson/features/catalog/domain/entities/product_variant_listing.dart';
import 'package:boson/features/catalog/domain/product_list_query.dart';
import 'package:boson/features/catalog/domain/repositories/catalog_repository.dart';

/// Maps catalog rows and PostgREST errors into [Result].
final class SupabaseCatalogRepository implements CatalogRepository {
  /// [dataSource] performs the queries. Parsers run in this class so a bad
  /// row becomes [UnexpectedFailure] at the repository boundary.
  const SupabaseCatalogRepository(this._dataSource);

  final CatalogRemoteDataSource _dataSource;

  @override
  Future<Result<List<Category>>> getCategories() {
    return _run(() async {
      final rows = await _dataSource.fetchCategories();
      return Ok(rows.map(parseCategory).toList(growable: false));
    });
  }

  @override
  Future<Result<List<ProductListing>>> getProducts(ProductListQuery query) {
    return _run(() async {
      // The route category wins. Search stores its category on the filters
      // and leaves the route id null.
      final rows = await _dataSource.fetchListings(
        categoryId: query.categoryId ?? query.filters.categoryId,
        namePattern: query.namePattern,
        minPricePiasters: query.filters.minPricePiasters,
        maxPricePiasters: query.filters.maxPricePiasters,
        inStockOnly: query.filters.inStockOnly,
        minRating: query.filters.minRating,
        sort: query.sort,
        limit: query.limit,
        offset: query.offset,
      );
      return Ok(rows.map(parseProductListing).toList(growable: false));
    });
  }

  @override
  Future<Result<List<ProductListing>>> getListingsByIds(List<String> ids) {
    // An empty `in` list is not a valid PostgREST query. Skip the source.
    if (ids.isEmpty) {
      return Future<Result<List<ProductListing>>>.value(
        const Ok(<ProductListing>[]),
      );
    }
    return _run(() async {
      final rows = await _dataSource.fetchListingsByIds(ids);
      // Keep source order. PostgREST `in` does not follow [ids].
      return Ok(rows.map(parseProductListing).toList(growable: false));
    });
  }

  @override
  Future<Result<List<ProductVariantListing>>> getVariantsByIds(
    List<String> ids,
  ) {
    // An empty `in` list is not a valid PostgREST query. Skip the source.
    if (ids.isEmpty) {
      return Future<Result<List<ProductVariantListing>>>.value(
        const Ok(<ProductVariantListing>[]),
      );
    }
    return _run(() async {
      final rows = await _dataSource.fetchVariantsByIds(ids);
      // Keep source order. PostgREST `in` does not follow [ids].
      return Ok(rows.map(parseProductVariantListing).toList(growable: false));
    });
  }

  @override
  Future<Result<Product>> getProductDetails(String id) {
    final trimmed = id.trim();
    // An invalid uuid is `22P02` from Postgres, and that becomes
    // [ServerFailure]. A route id that is not a uuid is not found.
    if (!isCatalogId(trimmed)) {
      return Future<Result<Product>>.value(const Err(NotFoundFailure()));
    }
    return _run(() async {
      final row = await _dataSource.fetchProduct(trimmed);
      if (row == null) {
        return const Err(NotFoundFailure());
      }
      return Ok(parseProduct(row));
    });
  }

  Future<Result<T>> _run<T>(Future<Result<T>> Function() action) async {
    try {
      return await action();
    } on Object catch (error) {
      // Programming errors propagate. SDK and transport errors become
      // a Failure. [FormatException] from a parser is [UnexpectedFailure].
      return Err(mapException(error));
    }
  }
}
