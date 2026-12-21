import 'package:boson/features/catalog/data/models/catalog_rows.dart';
import 'package:flutter_test/flutter_test.dart';

const _phonesId = 'a1000000-0000-4000-8000-000000000001';
const _productId = 'a2000000-0000-4000-8000-000000000001';
const _variantId = 'a3000000-0000-4000-8000-000000000001';

void main() {
  group('parseCategory', () {
    test('reads a category row', () {
      final category = parseCategory({
        'id': _phonesId,
        'name': 'Phones',
        'slug': 'phones',
        'created_at': '2026-01-01T00:00:00Z',
      });

      expect(category.name, 'Phones');
      expect(category.slug, 'phones');
      expect(category.createdAt, DateTime.utc(2026));
      expect(category.createdAt.isUtc, isTrue);
    });
  });

  group('parseProductListing', () {
    test('reads a listing row', () {
      final listing = parseProductListing(_listingRow());

      expect(listing.name, 'Galaxy S24 Ultra 5G');
      expect(listing.minPricePiasters, 4899000);
      expect(listing.inStock, isTrue);
      expect(listing.rating.average, 4.8);
      expect(listing.rating.count, 128);
      expect(listing.rating.hasRatings, isTrue);
      expect(
        listing.thumbnailPath,
        'phones/galaxy-s24-ultra-5g/titanium-gray/1.png',
      );
    });

    test('reads an unrated product', () {
      final listing = parseProductListing(
        _listingRow(ratingAvg: null, ratingCount: 0),
      );

      expect(listing.rating.average, isNull);
      expect(listing.rating.hasRatings, isFalse);
    });

    test('reads a numeric rating string', () {
      final listing = parseProductListing(_listingRow(ratingAvg: '4.8'));

      expect(listing.rating.average, 4.8);
    });

    test('rejects a count of 0 with an average', () {
      expect(
        () => parseProductListing(_listingRow(ratingAvg: 4.8, ratingCount: 0)),
        _column('rating_avg'),
      );
    });

    test('rejects a positive count without an average', () {
      expect(
        () => parseProductListing(_listingRow(ratingAvg: null, ratingCount: 3)),
        _column('rating_avg'),
      );
    });

    test('rejects a timestamp without a timezone', () {
      expect(
        () =>
            parseProductListing(_listingRow(createdAt: '2026-06-17T17:00:00')),
        _column('created_at'),
      );
    });

    test('converts an explicit offset to UTC', () {
      final listing = parseProductListing(
        _listingRow(createdAt: '2026-06-17T19:00:00+02:00'),
      );

      expect(listing.createdAt, DateTime.utc(2026, 6, 17, 17));
      expect(listing.createdAt.isUtc, isTrue);
    });
  });

  group('parseProduct', () {
    test('reads specs in key order and embedded variants', () {
      final product = parseProduct(
        _productRow(
          specs: const {'Display': '6.8"', 'Battery': '5000 mAh'},
          variants: [_variantRow()],
        ),
      );

      expect(product.specs?.keys.toList(), ['Display', 'Battery']);
      expect(product.variants, hasLength(1));
      expect(product.variants.single.storageOrSize, '256 GB');
    });

    test('null specs stay null', () {
      final product = parseProduct(_productRow(variants: [_variantRow()]));

      expect(product.specs, isNull);
    });

    test('a specs array is rejected', () {
      expect(
        () => parseProduct(
          _productRow(specs: const ['Display'], variants: [_variantRow()]),
        ),
        _column('specs'),
      );
    });

    test('a specs scalar is rejected', () {
      expect(
        () => parseProduct(_productRow(specs: 1, variants: [_variantRow()])),
        _column('specs'),
      );
    });

    test('a non-string specs value is rejected', () {
      expect(
        () => parseProduct(
          _productRow(specs: const {'Display': 6}, variants: [_variantRow()]),
        ),
        _column('specs'),
      );
    });

    test('an empty variant list stays empty', () {
      final product = parseProduct(_productRow(variants: const []));

      expect(product.variants, isEmpty);
    });
  });

  group('parseProductVariant', () {
    test('reads a no-option variant', () {
      final variant = parseProductVariant(
        _variantRow(color: null, storageOrSize: null),
      );

      expect(variant.color, isNull);
      expect(variant.storageOrSize, isNull);
    });

    test('reads a color-only variant', () {
      final variant = parseProductVariant(
        _variantRow(color: 'Black', storageOrSize: null),
      );

      expect(variant.color, 'Black');
      expect(variant.storageOrSize, isNull);
    });

    test('keeps thumbnail_path separate from image_paths', () {
      final variant = parseProductVariant(
        _variantRow(
          thumbnailPath: 'phones/a/thumb.png',
          imagePaths: const ['phones/a/1.png', 'phones/a/2.png'],
        ),
      );

      expect(variant.thumbnailPath, 'phones/a/thumb.png');
      expect(variant.imagePaths, ['phones/a/1.png', 'phones/a/2.png']);
    });

    test('allows an empty image list', () {
      final variant = parseProductVariant(_variantRow(imagePaths: const []));

      expect(variant.imagePaths, isEmpty);
    });

    test('rejects a blank color', () {
      expect(
        () => parseProductVariant(_variantRow(color: '   ')),
        _column('color'),
      );
    });

    test('rejects an absolute image path', () {
      expect(
        () => parseProductVariant(
          _variantRow(imagePaths: const ['https://cdn.example/a.png']),
        ),
        _column('image_paths'),
      );
    });

    test('rejects a thumbnail path with a leading slash', () {
      expect(
        () => parseProductVariant(_variantRow(thumbnailPath: '/phones/a.png')),
        _column('thumbnail_path'),
      );
    });
  });

  group('parseProductVariantListing', () {
    test('reads a joined row with an embedded product name', () {
      final listing = parseProductVariantListing(_variantListingRow());

      expect(listing.id, _variantId);
      expect(listing.productName, 'Galaxy S24 Ultra 5G');
      expect(listing.storageOrSize, '256 GB');
      expect(
        listing.thumbnailPath,
        'phones/galaxy-s24-ultra-5g/titanium-gray/1.png',
      );
    });

    test('rejects a missing product embed', () {
      expect(
        () => parseProductVariantListing(_variantRow()),
        _column('products'),
      );
    });

    test('rejects a null product embed', () {
      expect(
        () => parseProductVariantListing(_variantListingRow(products: null)),
        _column('products'),
      );
    });

    test('rejects a list-shaped product embed', () {
      expect(
        () => parseProductVariantListing(
          _variantListingRow(
            products: [
              {'name': 'Galaxy S24 Ultra 5G'},
            ],
          ),
        ),
        _column('products'),
      );
    });

    test('rejects a missing product name', () {
      expect(
        () => parseProductVariantListing(
          _variantListingRow(products: <String, dynamic>{}),
        ),
        _column('name'),
      );
    });

    test('rejects a blank product name', () {
      expect(
        () => parseProductVariantListing(
          _variantListingRow(products: {'name': ''}),
        ),
        _column('name'),
      );
    });
  });
}

Matcher _column(String name) {
  return throwsA(
    isA<FormatException>().having((error) => error.message, 'message', name),
  );
}

Map<String, dynamic> _listingRow({
  Object? ratingAvg = 4.8,
  int ratingCount = 128,
  String createdAt = '2026-06-17T17:00:00+00:00',
}) {
  return {
    'id': _productId,
    'category_id': _phonesId,
    'name': 'Galaxy S24 Ultra 5G',
    'description': 'Titanium flagship.',
    'created_at': createdAt,
    'rating_avg': ratingAvg,
    'rating_count': ratingCount,
    'min_price_piasters': 4899000,
    'in_stock': true,
    'thumbnail_path': 'phones/galaxy-s24-ultra-5g/titanium-gray/1.png',
  };
}

Map<String, dynamic> _productRow({
  Object? specs,
  required List<Map<String, dynamic>> variants,
}) {
  return {
    'id': _productId,
    'category_id': _phonesId,
    'name': 'Galaxy S24 Ultra 5G',
    'description': 'Titanium flagship.',
    'specs': specs,
    'rating_avg': 4.8,
    'rating_count': 128,
    'created_at': '2026-06-17T17:00:00+00:00',
    'product_variants': variants,
  };
}

Map<String, dynamic> _variantRow({
  Object? color = 'Titanium Gray',
  Object? storageOrSize = '256 GB',
  Object? thumbnailPath = 'phones/galaxy-s24-ultra-5g/titanium-gray/1.png',
  List<String> imagePaths = const [
    'phones/galaxy-s24-ultra-5g/titanium-gray/1.png',
    'phones/galaxy-s24-ultra-5g/titanium-gray/2.png',
  ],
}) {
  return {
    'id': _variantId,
    'product_id': _productId,
    'color': color,
    'storage_or_size': storageOrSize,
    'price_piasters': 4899000,
    'stock': 24,
    'thumbnail_path': thumbnailPath,
    'image_paths': imagePaths,
  };
}

Map<String, dynamic> _variantListingRow({
  Object? products = const {'name': 'Galaxy S24 Ultra 5G'},
}) {
  return {..._variantRow(), 'products': products};
}
