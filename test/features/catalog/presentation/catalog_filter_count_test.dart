import 'package:boson/features/catalog/domain/catalog_filters.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_list_controls.dart';
import 'package:flutter_test/flutter_test.dart';

const _phonesId = 'a1000000-0000-4000-8000-000000000001';

void main() {
  test('empty filters count as zero', () {
    expect(catalogFilterCount(CatalogFilters.empty, countCategory: true), 0);
  });

  test('a minimum rating counts as one filter', () {
    expect(
      catalogFilterCount(CatalogFilters(minRating: 4), countCategory: true),
      1,
    );
    expect(
      catalogFilterCount(CatalogFilters(minRating: 3), countCategory: false),
      1,
    );
  });

  test('rating adds to the other applied filters', () {
    final filters = CatalogFilters(
      categoryId: _phonesId,
      minPricePiasters: 1000,
      maxPricePiasters: 5000,
      inStockOnly: true,
      minRating: 4,
    );
    expect(catalogFilterCount(filters, countCategory: true), 4);
    expect(catalogFilterCount(filters, countCategory: false), 3);
  });

  test('category counts only when the sheet owns it', () {
    final filters = CatalogFilters(categoryId: _phonesId, minRating: 4);
    expect(catalogFilterCount(filters, countCategory: true), 2);
    expect(catalogFilterCount(filters, countCategory: false), 1);
  });
}
