import 'package:boson/features/catalog/domain/entities/product_listing.dart';
import 'package:boson/features/catalog/domain/entities/product_rating.dart';
import 'package:boson/features/catalog/presentation/price_span.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('priceSpanFromListings', () {
    test('floors the minimum and ceils the maximum', () {
      final span = priceSpanFromListings([_listing(10050), _listing(20000)]);

      expect(span, const PriceSpan(minPounds: 100, maxPounds: 200));
    });

    test('a whole-pound price has no slider range', () {
      final span = priceSpanFromListings([_listing(4899000)]);

      expect(span, const PriceSpan(minPounds: 48990, maxPounds: 48990));
      expect(span!.canSlide, isFalse);
    });

    test('an empty list has no span', () {
      expect(priceSpanFromListings(const []), isNull);
    });
  });

  group('appliedPriceBounds', () {
    const span = PriceSpan(minPounds: 100, maxPounds: 200);

    test('the full span sends no price predicate', () {
      expect(appliedPriceBounds(span: span, minPounds: 100, maxPounds: 200), (
        minPricePiasters: null,
        maxPricePiasters: null,
      ));
    });

    test('a narrower span sends both bounds in piasters', () {
      expect(appliedPriceBounds(span: span, minPounds: 150, maxPounds: 180), (
        minPricePiasters: 15000,
        maxPricePiasters: 18000,
      ));
    });

    test('a single price sends no price predicate', () {
      const single = PriceSpan(minPounds: 48990, maxPounds: 48990);

      expect(
        appliedPriceBounds(span: single, minPounds: 48990, maxPounds: 48990),
        (minPricePiasters: null, maxPricePiasters: null),
      );
    });
  });
}

ProductListing _listing(int minPricePiasters) {
  return ProductListing(
    id: 'a2000000-0000-4000-8000-000000000001',
    categoryId: 'a1000000-0000-4000-8000-000000000001',
    name: 'Phone',
    description: null,
    createdAt: DateTime.utc(2026),
    rating: const ProductRating(average: null, count: 0),
    minPricePiasters: minPricePiasters,
    inStock: true,
    thumbnailPath: null,
  );
}
