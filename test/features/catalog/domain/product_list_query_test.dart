import 'package:boson/features/catalog/domain/catalog_filters.dart';
import 'package:boson/features/catalog/domain/product_list_query.dart';
import 'package:boson/features/catalog/domain/product_list_sort.dart';
import 'package:flutter_test/flutter_test.dart';

const _phonesId = 'a1000000-0000-4000-8000-000000000001';

void main() {
  group('ProductListQuery', () {
    test('rejects a negative offset', () {
      expect(() => ProductListQuery(offset: -1), throwsArgumentError);
    });

    test('rejects a limit below 1', () {
      expect(() => ProductListQuery(limit: 0), throwsArgumentError);
      expect(() => ProductListQuery(limit: -2), throwsArgumentError);
    });

    test('rejects an offset without a limit', () {
      expect(() => ProductListQuery(offset: 8), throwsArgumentError);
    });

    test('rejects a category id that is not a uuid', () {
      expect(() => ProductListQuery(categoryId: 'phones'), throwsArgumentError);
      expect(() => ProductListQuery(categoryId: ''), throwsArgumentError);
    });

    test('accepts the whole catalog', () {
      final query = ProductListQuery();

      expect(query.categoryId, isNull);
      expect(query.limit, isNull);
      expect(query.offset, 0);
    });

    test('accepts a uuid category id', () {
      final query = ProductListQuery(categoryId: _phonesId);

      expect(query.categoryId, _phonesId);
      expect(query.limit, isNull);
    });

    test('accepts an uppercase uuid category id', () {
      final query = ProductListQuery(
        categoryId: 'A1000000-0000-4000-8000-000000000001',
      );

      expect(query.categoryId, 'A1000000-0000-4000-8000-000000000001');
    });

    test('accepts a limit with offset 0', () {
      final query = ProductListQuery(limit: 8);

      expect(query.limit, 8);
      expect(query.offset, 0);
      expect(query.searchText, isEmpty);
      expect(query.namePattern, isNull);
      expect(query.filters, CatalogFilters.empty);
      expect(query.sort, ProductListSort.newest);
    });

    test('keeps search, filters, and sort on the value', () {
      final filters = CatalogFilters(
        categoryId: _phonesId,
        minPricePiasters: 100,
        maxPricePiasters: 200,
        inStockOnly: true,
      );
      final query = ProductListQuery(
        searchText: 'phone',
        namePattern: '%phone%',
        filters: filters,
        sort: ProductListSort.priceAscending,
        limit: 9,
      );

      expect(query.searchText, 'phone');
      expect(query.namePattern, '%phone%');
      expect(query.filters, filters);
      expect(query.sort, ProductListSort.priceAscending);
      expect(query, isNot(ProductListQuery(limit: 9)));
    });

    test('keeps a rating sort and a minimum rating on the value', () {
      final filters = CatalogFilters(minRating: 4);
      final query = ProductListQuery(
        filters: filters,
        sort: ProductListSort.rating,
        limit: 8,
      );

      expect(query.filters, filters);
      expect(query.filters.minRating, 4);
      expect(query.sort, ProductListSort.rating);
      expect(
        query,
        isNot(
          ProductListQuery(filters: CatalogFilters(minRating: 3), limit: 8),
        ),
      );
    });
  });

  group('CatalogFilters', () {
    test('rejects a category id that is not a uuid', () {
      expect(() => CatalogFilters(categoryId: 'phones'), throwsArgumentError);
    });

    test('rejects a negative price and a minimum above the maximum', () {
      expect(() => CatalogFilters(minPricePiasters: -1), throwsArgumentError);
      expect(() => CatalogFilters(maxPricePiasters: -1), throwsArgumentError);
      expect(
        () => CatalogFilters(minPricePiasters: 20, maxPricePiasters: 10),
        throwsArgumentError,
      );
    });

    test('allows one price bound', () {
      final filters = CatalogFilters(minPricePiasters: 0);

      expect(filters.minPricePiasters, 0);
      expect(filters.maxPricePiasters, isNull);
      expect(filters.inStockOnly, isFalse);
      expect(filters.minRating, isNull);
    });

    test('rejects a minimum rating other than 3 or 4', () {
      expect(() => CatalogFilters(minRating: 2), throwsArgumentError);
      expect(() => CatalogFilters(minRating: 5), throwsArgumentError);
      expect(() => CatalogFilters(minRating: 0), throwsArgumentError);
    });

    test('accepts a null minimum rating and the 3 and 4 bounds', () {
      expect(CatalogFilters().minRating, isNull);
      expect(CatalogFilters(minRating: 3).minRating, 3);
      expect(CatalogFilters(minRating: 4).minRating, 4);
    });

    test('empty filters equal a default value and share a hash code', () {
      final filters = CatalogFilters();

      expect(filters, CatalogFilters.empty);
      expect(filters.hashCode, CatalogFilters.empty.hashCode);
      expect(filters.minRating, isNull);
    });

    test('a different minimum rating is not equal', () {
      final unrated = CatalogFilters();
      final threePlus = CatalogFilters(minRating: 3);
      final fourPlus = CatalogFilters(minRating: 4);
      final sameFourPlus = CatalogFilters(minRating: 4);

      expect(unrated, isNot(equals(threePlus)));
      expect(threePlus, isNot(equals(fourPlus)));
      expect(fourPlus, sameFourPlus);
      expect(fourPlus.hashCode, sameFourPlus.hashCode);
    });
  });
}
