import 'dart:io';

import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/catalog/data/datasources/catalog_remote_data_source.dart';
import 'package:boson/features/catalog/data/repositories/supabase_catalog_repository.dart';
import 'package:boson/features/catalog/domain/entities/category.dart';
import 'package:boson/features/catalog/domain/entities/product.dart';
import 'package:boson/features/catalog/domain/entities/product_listing.dart';
import 'package:boson/features/catalog/domain/entities/product_variant_listing.dart';
import 'package:boson/features/catalog/domain/catalog_filters.dart';
import 'package:boson/features/catalog/domain/product_list_query.dart';
import 'package:boson/features/catalog/domain/product_list_sort.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _phonesId = 'a1000000-0000-4000-8000-000000000001';
const _productId = 'a2000000-0000-4000-8000-000000000001';
const _secondProductId = 'a2000000-0000-4000-8000-000000000002';
const _variantId = 'a3000000-0000-4000-8000-000000000001';
const _secondVariantId = 'a3000000-0000-4000-8000-000000000002';

void main() {
  late _FakeCatalogRemoteDataSource source;
  late SupabaseCatalogRepository repository;

  setUp(() {
    source = _FakeCatalogRemoteDataSource();
    repository = SupabaseCatalogRepository(source);
  });

  group('getCategories', () {
    test('returns categories in source order', () async {
      source.categories = [
        _categoryRow(name: 'Phones', slug: 'phones'),
        _categoryRow(
          id: 'a1000000-0000-4000-8000-000000000002',
          name: 'Tablets',
          slug: 'tablets',
          createdAt: '2026-01-01T00:00:01Z',
        ),
      ];

      final result = await repository.getCategories();

      expect(result, isA<Ok<List<Category>>>());
      final categories = (result as Ok<List<Category>>).value;
      expect(categories.map((category) => category.slug), [
        'phones',
        'tablets',
      ]);
    });

    test('maps a postgrest exception to a server failure', () async {
      source.error = const PostgrestException(message: 'db error', code: '500');

      final result = await repository.getCategories();

      expect(result, isA<Err<List<Category>>>());
      expect((result as Err<List<Category>>).failure, isA<ServerFailure>());
    });

    test('maps a socket exception to a network failure', () async {
      source.error = const SocketException('failed');

      final result = await repository.getCategories();

      expect(result, isA<Err<List<Category>>>());
      expect((result as Err<List<Category>>).failure, isA<NetworkFailure>());
    });

    test('programming errors propagate', () {
      source.error = ArgumentError('bug');

      expect(repository.getCategories(), throwsArgumentError);
    });
  });

  group('getProducts', () {
    test('forwards category, limit, and offset', () async {
      source.listings = [_listingRow()];

      final result = await repository.getProducts(
        ProductListQuery(categoryId: _phonesId, limit: 8, offset: 8),
      );

      expect(source.categoryId, _phonesId);
      expect(source.limit, 8);
      expect(source.offset, 8);
      expect(source.namePattern, isNull);
      expect(source.inStockOnly, isFalse);
      expect(source.minRating, isNull);
      expect(source.sort, ProductListSort.newest);
      expect(result, isA<Ok<List<ProductListing>>>());
      expect((result as Ok<List<ProductListing>>).value.single.name, 'Nokia');
    });

    test('forwards search, price, availability, and sort', () async {
      const tabletsId = 'a1000000-0000-4000-8000-000000000002';

      await repository.getProducts(
        ProductListQuery(
          namePattern: '%100\\%%',
          sort: ProductListSort.priceDescending,
          filters: CatalogFilters(
            categoryId: tabletsId,
            minPricePiasters: 100000,
            maxPricePiasters: 500000,
            inStockOnly: true,
          ),
          limit: 9,
        ),
      );

      expect(source.categoryId, tabletsId);
      expect(source.namePattern, '%100\\%%');
      expect(source.minPricePiasters, 100000);
      expect(source.maxPricePiasters, 500000);
      expect(source.inStockOnly, isTrue);
      expect(source.minRating, isNull);
      expect(source.sort, ProductListSort.priceDescending);
    });

    test('forwards a 4+ minimum rating and rating sort', () async {
      await repository.getProducts(
        ProductListQuery(
          sort: ProductListSort.rating,
          filters: CatalogFilters(minRating: 4),
        ),
      );

      expect(source.minRating, 4);
      expect(source.sort, ProductListSort.rating);
    });

    test('forwards a 3+ minimum rating', () async {
      await repository.getProducts(
        ProductListQuery(filters: CatalogFilters(minRating: 3)),
      );

      expect(source.minRating, 3);
      expect(source.sort, ProductListSort.newest);
    });

    test('a route category wins over the filter category', () async {
      const tabletsId = 'a1000000-0000-4000-8000-000000000002';

      await repository.getProducts(
        ProductListQuery(
          categoryId: _phonesId,
          filters: CatalogFilters(categoryId: tabletsId, minRating: 4),
        ),
      );

      expect(source.categoryId, _phonesId);
      expect(source.minRating, 4);
    });

    test('asks for the whole result when limit is null', () async {
      await repository.getProducts(ProductListQuery());

      expect(source.categoryId, isNull);
      expect(source.minRating, isNull);
      expect(source.limit, isNull);
      expect(source.offset, 0);
    });

    test('maps a bad row to an unexpected failure', () async {
      source.listings = [_listingRow(createdAt: '2026-06-17T17:00:00')];

      final result = await repository.getProducts(ProductListQuery());

      expect(result, isA<Err<List<ProductListing>>>());
      expect(
        (result as Err<List<ProductListing>>).failure,
        isA<UnexpectedFailure>(),
      );
    });
  });

  group('getProductDetails', () {
    test('returns the product when a row is visible', () async {
      source.product = _productRow();

      final result = await repository.getProductDetails(_productId);

      expect(result, isA<Ok<Product>>());
      final product = (result as Ok<Product>).value;
      expect(product.variants.single.color, isNull);
      expect(product.variants.single.thumbnailPath, 'appliances/kettle/1.png');
    });

    test('a missing row is not found', () async {
      final result = await repository.getProductDetails(_productId);

      expect(result, isA<Err<Product>>());
      expect((result as Err<Product>).failure, isA<NotFoundFailure>());
      expect(source.productCalls, 1);
    });

    test('a malformed id is not found and does not query', () async {
      final result = await repository.getProductDetails('not-a-uuid');

      expect(result, isA<Err<Product>>());
      expect((result as Err<Product>).failure, isA<NotFoundFailure>());
      expect(source.productCalls, 0);
    });

    test('trims the id before querying', () async {
      source.product = _productRow();

      await repository.getProductDetails('  $_productId  ');

      expect(source.productId, _productId);
    });
  });

  group('getListingsByIds', () {
    test('empty ids return an empty list and skip the source', () async {
      source.error = StateError('source should not be called');

      final result = await repository.getListingsByIds(const []);

      expect(result, isA<Ok<List<ProductListing>>>());
      expect((result as Ok<List<ProductListing>>).value, isEmpty);
      expect(source.listingsByIdsCalls, 0);
    });

    test('forwards the given ids to the source', () async {
      source.listingsByIds = [_listingRow()];

      await repository.getListingsByIds([_productId, _secondProductId]);

      expect(source.listingIds, [_productId, _secondProductId]);
      expect(source.listingsByIdsCalls, 1);
    });

    test('returns parsed listings for the rows the source returns', () async {
      source.listingsByIds = [_listingRow()];

      final result = await repository.getListingsByIds([
        _productId,
        _secondProductId,
      ]);

      expect(result, isA<Ok<List<ProductListing>>>());
      final listings = (result as Ok<List<ProductListing>>).value;
      expect(listings, hasLength(1));
      expect(listings.single.id, _productId);
      expect(listings.single.name, 'Nokia');
    });

    test('keeps source order when it differs from the requested ids', () async {
      source.listingsByIds = [
        _listingRow(id: _secondProductId, name: 'Pixel'),
        _listingRow(),
      ];

      final result = await repository.getListingsByIds([
        _productId,
        _secondProductId,
      ]);

      expect(result, isA<Ok<List<ProductListing>>>());
      expect(
        (result as Ok<List<ProductListing>>).value.map((listing) => listing.id),
        [_secondProductId, _productId],
      );
    });

    test('a missing id batch is an empty list', () async {
      final result = await repository.getListingsByIds([_productId]);

      expect(result, isA<Ok<List<ProductListing>>>());
      expect((result as Ok<List<ProductListing>>).value, isEmpty);
      expect(source.listingsByIdsCalls, 1);
    });

    test('maps a bad row to an unexpected failure', () async {
      source.listingsByIds = [_listingRow(createdAt: '2026-06-17T17:00:00')];

      final result = await repository.getListingsByIds([_productId]);

      expect(result, isA<Err<List<ProductListing>>>());
      expect(
        (result as Err<List<ProductListing>>).failure,
        isA<UnexpectedFailure>(),
      );
    });

    test('maps a socket exception to a network failure', () async {
      source.error = const SocketException('failed');

      final result = await repository.getListingsByIds([_productId]);

      expect(result, isA<Err<List<ProductListing>>>());
      expect(
        (result as Err<List<ProductListing>>).failure,
        isA<NetworkFailure>(),
      );
    });

    test('maps a postgrest exception to a server failure', () async {
      source.error = const PostgrestException(message: 'db error', code: '500');

      final result = await repository.getListingsByIds([_productId]);

      expect(result, isA<Err<List<ProductListing>>>());
      expect(
        (result as Err<List<ProductListing>>).failure,
        isA<ServerFailure>(),
      );
    });
  });

  group('getVariantsByIds', () {
    test('empty ids return an empty list and skip the source', () async {
      source.error = StateError('source should not be called');

      final result = await repository.getVariantsByIds(const []);

      expect(result, isA<Ok<List<ProductVariantListing>>>());
      expect((result as Ok<List<ProductVariantListing>>).value, isEmpty);
      expect(source.variantsByIdsCalls, 0);
    });

    test('forwards the given ids to the source', () async {
      source.variantsByIds = [_variantListingRow()];

      await repository.getVariantsByIds([_variantId, _secondVariantId]);

      expect(source.variantIds, [_variantId, _secondVariantId]);
      expect(source.variantsByIdsCalls, 1);
    });

    test('returns parsed variants for the rows the source returns', () async {
      source.variantsByIds = [_variantListingRow()];

      final result = await repository.getVariantsByIds([
        _variantId,
        _secondVariantId,
      ]);

      expect(result, isA<Ok<List<ProductVariantListing>>>());
      final variants = (result as Ok<List<ProductVariantListing>>).value;
      expect(variants, hasLength(1));
      expect(variants.single.id, _variantId);
      expect(variants.single.productName, 'Galaxy S24 Ultra 5G');
      expect(variants.single.pricePiasters, 4899000);
      expect(variants.single.stock, 24);
      expect(variants.single.color, 'Titanium Gray');
      expect(variants.single.storageOrSize, '256 GB');
      expect(
        variants.single.thumbnailPath,
        'phones/galaxy-s24-ultra-5g/titanium-gray/1.png',
      );
    });

    test('keeps source order when it differs from the requested ids', () async {
      source.variantsByIds = [
        _variantListingRow(id: _secondVariantId, productName: 'Pixel'),
        _variantListingRow(),
      ];

      final result = await repository.getVariantsByIds([
        _variantId,
        _secondVariantId,
      ]);

      expect(result, isA<Ok<List<ProductVariantListing>>>());
      expect(
        (result as Ok<List<ProductVariantListing>>).value.map(
          (variant) => variant.id,
        ),
        [_secondVariantId, _variantId],
      );
    });

    test('a missing id batch is an empty list', () async {
      final result = await repository.getVariantsByIds([_variantId]);

      expect(result, isA<Ok<List<ProductVariantListing>>>());
      expect((result as Ok<List<ProductVariantListing>>).value, isEmpty);
      expect(source.variantsByIdsCalls, 1);
    });

    test(
      'maps a missing nested product name to an unexpected failure',
      () async {
        source.variantsByIds = [_variantListingRow(includeProduct: false)];

        final result = await repository.getVariantsByIds([_variantId]);

        expect(result, isA<Err<List<ProductVariantListing>>>());
        expect(
          (result as Err<List<ProductVariantListing>>).failure,
          isA<UnexpectedFailure>(),
        );
      },
    );

    test('maps a socket exception to a network failure', () async {
      source.error = const SocketException('failed');

      final result = await repository.getVariantsByIds([_variantId]);

      expect(result, isA<Err<List<ProductVariantListing>>>());
      expect(
        (result as Err<List<ProductVariantListing>>).failure,
        isA<NetworkFailure>(),
      );
    });

    test('maps a postgrest exception to a server failure', () async {
      source.error = const PostgrestException(message: 'db error', code: '500');

      final result = await repository.getVariantsByIds([_variantId]);

      expect(result, isA<Err<List<ProductVariantListing>>>());
      expect(
        (result as Err<List<ProductVariantListing>>).failure,
        isA<ServerFailure>(),
      );
    });
  });
}

Map<String, dynamic> _categoryRow({
  String id = _phonesId,
  required String name,
  required String slug,
  String createdAt = '2026-01-01T00:00:00Z',
}) {
  return {'id': id, 'name': name, 'slug': slug, 'created_at': createdAt};
}

Map<String, dynamic> _listingRow({
  String id = _productId,
  String name = 'Nokia',
  String createdAt = '2026-06-17T17:00:00+00:00',
}) {
  return {
    'id': id,
    'category_id': _phonesId,
    'name': name,
    'description': null,
    'created_at': createdAt,
    'rating_avg': null,
    'rating_count': 0,
    'min_price_piasters': 399900,
    'in_stock': true,
    'thumbnail_path': 'phones/nokia-g22/blue/1.png',
  };
}

Map<String, dynamic> _productRow() {
  return {
    'id': _productId,
    'category_id': _phonesId,
    'name': 'Kettle',
    'description': null,
    'specs': null,
    'rating_avg': null,
    'rating_count': 0,
    'created_at': '2026-06-17T02:00:00+00:00',
    'product_variants': [
      {
        'id': 'a3000000-0000-4000-8000-000000000001',
        'product_id': _productId,
        'color': null,
        'storage_or_size': null,
        'price_piasters': 89900,
        'stock': 6,
        'thumbnail_path': 'appliances/kettle/1.png',
        'image_paths': ['appliances/kettle/1.png'],
      },
    ],
  };
}

Map<String, dynamic> _variantListingRow({
  String id = _variantId,
  String productName = 'Galaxy S24 Ultra 5G',
  bool includeProduct = true,
}) {
  return {
    'id': id,
    'product_id': _productId,
    'color': 'Titanium Gray',
    'storage_or_size': '256 GB',
    'price_piasters': 4899000,
    'stock': 24,
    'thumbnail_path': 'phones/galaxy-s24-ultra-5g/titanium-gray/1.png',
    'image_paths': [
      'phones/galaxy-s24-ultra-5g/titanium-gray/1.png',
      'phones/galaxy-s24-ultra-5g/titanium-gray/2.png',
    ],
    if (includeProduct) 'products': {'name': productName},
  };
}

final class _FakeCatalogRemoteDataSource implements CatalogRemoteDataSource {
  List<Map<String, dynamic>> categories = const [];
  List<Map<String, dynamic>> listings = const [];
  List<Map<String, dynamic>> listingsByIds = const [];
  List<Map<String, dynamic>> variantsByIds = const [];
  Map<String, dynamic>? product;
  Object? error;
  String? categoryId;
  String? namePattern;
  int? minPricePiasters;
  int? maxPricePiasters;
  bool inStockOnly = false;
  int? minRating;
  ProductListSort sort = ProductListSort.newest;
  int? limit;
  int? offset;
  String? productId;
  int productCalls = 0;
  List<String>? listingIds;
  int listingsByIdsCalls = 0;
  List<String>? variantIds;
  int variantsByIdsCalls = 0;

  @override
  Future<List<Map<String, dynamic>>> fetchCategories() {
    _throwIfNeeded();
    return Future<List<Map<String, dynamic>>>.value(categories);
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
    _throwIfNeeded();
    this.categoryId = categoryId;
    this.namePattern = namePattern;
    this.minPricePiasters = minPricePiasters;
    this.maxPricePiasters = maxPricePiasters;
    this.inStockOnly = inStockOnly;
    this.minRating = minRating;
    this.sort = sort;
    this.limit = limit;
    this.offset = offset;
    return Future<List<Map<String, dynamic>>>.value(listings);
  }

  @override
  Future<Map<String, dynamic>?> fetchProduct(String id) {
    _throwIfNeeded();
    productId = id;
    productCalls++;
    return Future<Map<String, dynamic>?>.value(product);
  }

  @override
  Future<List<Map<String, dynamic>>> fetchListingsByIds(List<String> ids) {
    _throwIfNeeded();
    listingIds = List<String>.of(ids);
    listingsByIdsCalls++;
    return Future<List<Map<String, dynamic>>>.value(listingsByIds);
  }

  @override
  Future<List<Map<String, dynamic>>> fetchVariantsByIds(List<String> ids) {
    _throwIfNeeded();
    variantIds = List<String>.of(ids);
    variantsByIdsCalls++;
    return Future<List<Map<String, dynamic>>>.value(variantsByIds);
  }

  void _throwIfNeeded() {
    final thrown = error;
    if (thrown != null) {
      throw thrown;
    }
  }
}
