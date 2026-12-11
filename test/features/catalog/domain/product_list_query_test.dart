import 'package:boson/features/catalog/domain/product_list_query.dart';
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
    });
  });
}
