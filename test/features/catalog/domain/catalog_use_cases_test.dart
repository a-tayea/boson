import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/catalog/domain/entities/category.dart';
import 'package:boson/features/catalog/domain/entities/product.dart';
import 'package:boson/features/catalog/domain/entities/product_listing.dart';
import 'package:boson/features/catalog/domain/entities/product_variant_listing.dart';
import 'package:boson/features/catalog/domain/product_list_query.dart';
import 'package:boson/features/catalog/domain/repositories/catalog_repository.dart';
import 'package:boson/features/catalog/domain/use_cases/catalog_use_cases.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const categories = Ok<List<Category>>(<Category>[]);
  const listings = Ok<List<ProductListing>>(<ProductListing>[]);
  const missing = Err<Product>(NotFoundFailure());

  group('GetCategories', () {
    test('forwards the call', () async {
      final repository = _FakeCatalogRepository(categoriesResult: categories);

      final actual = await GetCategories(repository).call();

      expect(actual, same(categories));
      expect(repository.categoryCalls, 1);
    });
  });

  group('GetProducts', () {
    test('a blank search keeps the query and sends no name pattern', () async {
      final repository = _FakeCatalogRepository(productsResult: listings);
      final query = ProductListQuery(
        categoryId: 'a1000000-0000-4000-8000-000000000001',
        limit: 8,
        searchText: '  ',
      );

      final actual = await GetProducts(repository).call(query);

      expect(actual, same(listings));
      expect(repository.query, isNot(same(query)));
      expect(
        repository.query,
        ProductListQuery(
          categoryId: 'a1000000-0000-4000-8000-000000000001',
          limit: 8,
        ),
      );
      expect(repository.query?.namePattern, isNull);
    });

    test('one character does not send a name pattern', () async {
      final repository = _FakeCatalogRepository(productsResult: listings);

      await GetProducts(repository).call(ProductListQuery(searchText: ' a '));

      expect(repository.query?.searchText, 'a');
      expect(repository.query?.namePattern, isNull);
    });

    test('two characters send an escaped contains pattern', () async {
      final repository = _FakeCatalogRepository(productsResult: listings);

      await GetProducts(repository)
          .call(ProductListQuery(searchText: ' 100%_a\\ '));

      expect(repository.query?.searchText, '100%_a\\');
      expect(repository.query?.namePattern, '%100\\%\\_a\\\\%');
    });
  });

  group('GetProductDetails', () {
    test('forwards the id', () async {
      final repository = _FakeCatalogRepository(detailsResult: missing);

      final actual = await GetProductDetails(repository).call('product-1');

      expect(actual, same(missing));
      expect(repository.productId, 'product-1');
    });
  });

  group('GetListingsByIds', () {
    test('forwards the ids', () async {
      final repository = _FakeCatalogRepository(listingsByIdsResult: listings);
      const ids = [
        'a2000000-0000-4000-8000-000000000001',
        'a2000000-0000-4000-8000-000000000002',
      ];

      final actual = await GetListingsByIds(repository).call(ids);

      expect(actual, same(listings));
      expect(repository.listingIds, same(ids));
    });
  });

  group('GetVariantsByIds', () {
    test('forwards the ids', () async {
      const variants = Ok<List<ProductVariantListing>>(
        <ProductVariantListing>[],
      );
      final repository = _FakeCatalogRepository(variantsByIdsResult: variants);
      const ids = [
        'a3000000-0000-4000-8000-000000000001',
        'a3000000-0000-4000-8000-000000000002',
      ];

      final actual = await GetVariantsByIds(repository).call(ids);

      expect(actual, same(variants));
      expect(repository.variantIds, same(ids));
    });
  });
}

final class _FakeCatalogRepository implements CatalogRepository {
  _FakeCatalogRepository({
    this.categoriesResult = const Ok(<Category>[]),
    this.productsResult = const Ok(<ProductListing>[]),
    this.detailsResult = const Err(NotFoundFailure()),
    this.listingsByIdsResult = const Ok(<ProductListing>[]),
    this.variantsByIdsResult = const Ok(<ProductVariantListing>[]),
  });

  final Result<List<Category>> categoriesResult;
  final Result<List<ProductListing>> productsResult;
  final Result<Product> detailsResult;
  final Result<List<ProductListing>> listingsByIdsResult;
  final Result<List<ProductVariantListing>> variantsByIdsResult;
  int categoryCalls = 0;
  ProductListQuery? query;
  String? productId;
  List<String>? listingIds;
  List<String>? variantIds;

  @override
  Future<Result<List<Category>>> getCategories() {
    categoryCalls++;
    return Future<Result<List<Category>>>.value(categoriesResult);
  }

  @override
  Future<Result<List<ProductListing>>> getProducts(ProductListQuery query) {
    this.query = query;
    return Future<Result<List<ProductListing>>>.value(productsResult);
  }

  @override
  Future<Result<Product>> getProductDetails(String id) {
    productId = id;
    return Future<Result<Product>>.value(detailsResult);
  }

  @override
  Future<Result<List<ProductListing>>> getListingsByIds(List<String> ids) {
    listingIds = ids;
    return Future<Result<List<ProductListing>>>.value(listingsByIdsResult);
  }

  @override
  Future<Result<List<ProductVariantListing>>> getVariantsByIds(
    List<String> ids,
  ) {
    variantIds = ids;
    return Future<Result<List<ProductVariantListing>>>.value(
      variantsByIdsResult,
    );
  }
}
