import 'package:boson/features/catalog/domain/entities/category.dart';
import 'package:boson/features/catalog/domain/entities/product.dart';
import 'package:boson/features/catalog/domain/entities/product_listing.dart';
import 'package:boson/features/catalog/domain/entities/product_rating.dart';
import 'package:boson/features/catalog/domain/entities/product_variant.dart';
import 'package:boson/features/catalog/domain/entities/product_variant_listing.dart';
import 'package:flutter_test/flutter_test.dart';

const _phonesId = 'a1000000-0000-4000-8000-000000000001';
const _productId = 'a2000000-0000-4000-8000-000000000001';
const _variantId = 'a3000000-0000-4000-8000-000000000001';
const _otherVariantId = 'a3000000-0000-4000-8000-000000000002';

void main() {
  group('Category equality', () {
    test('equal values share a hash code', () {
      final first = _category();
      final second = _category();

      expect(first, second);
      expect(first.hashCode, second.hashCode);
    });

    test('a different slug is not equal', () {
      final phones = _category();
      final tablets = _category(slug: 'tablets');

      expect(phones, isNot(equals(tablets)));
    });
  });

  group('ProductListing equality', () {
    test('equal values share a hash code', () {
      final first = _listing();
      final second = _listing();

      expect(first, second);
      expect(first.hashCode, second.hashCode);
    });

    test('a different price is not equal', () {
      expect(_listing(), isNot(equals(_listing(minPricePiasters: 100))));
    });
  });

  group('ProductVariant equality', () {
    test('a no-option variant equals a copy and shares its hash code', () {
      final first = _noOption();
      final second = _noOption();

      expect(first, second);
      expect(first.hashCode, second.hashCode);
    });

    test('a color-only variant equals a copy', () {
      expect(_colorOnly(), _colorOnly());
      expect(_colorOnly().hashCode, _colorOnly().hashCode);
    });

    test('a different image list is not equal', () {
      final first = _noOption();
      final second = _noOption(imagePaths: const ['appliances/kettle/2.png']);

      expect(first, isNot(equals(second)));
    });
  });

  group('ProductVariantListing equality', () {
    test('equal values share a hash code', () {
      final first = _variantListing();
      final second = _variantListing();

      expect(first, second);
      expect(first.hashCode, second.hashCode);
    });

    test('a different product name is not equal', () {
      expect(
        _variantListing(),
        isNot(equals(_variantListing(productName: 'Pixel'))),
      );
    });
  });

  group('Product equality', () {
    test('nested specs and variants are equal and share a hash code', () {
      final first = _product();
      final second = _product();

      expect(first, second);
      expect(first.hashCode, second.hashCode);
    });

    test('a different specs entry is not equal', () {
      final first = _product();
      final second = _product(
        specs: const {'Display': '6.8"', 'Battery': '4000 mAh'},
      );

      expect(first, isNot(equals(second)));
    });

    test('a different variant list is not equal', () {
      final first = _product();
      final second = _product(variants: [_colorOnly()]);

      expect(first, isNot(equals(second)));
    });
  });
}

Category _category({String slug = 'phones'}) {
  return Category(
    id: _phonesId,
    name: 'Phones',
    slug: slug,
    createdAt: DateTime.utc(2026, 1, 1),
  );
}

ProductListing _listing({int minPricePiasters = 4899000}) {
  return ProductListing(
    id: _productId,
    categoryId: _phonesId,
    name: 'Galaxy S24 Ultra 5G',
    description: 'Titanium flagship.',
    createdAt: DateTime.utc(2026, 6, 17, 17),
    rating: const ProductRating(average: 4.8, count: 128),
    minPricePiasters: minPricePiasters,
    inStock: true,
    thumbnailPath: 'phones/galaxy-s24-ultra-5g/titanium-gray/1.png',
  );
}

ProductVariant _noOption({
  List<String> imagePaths = const ['appliances/kettle/1.png'],
}) {
  return ProductVariant(
    id: _variantId,
    productId: _productId,
    color: null,
    storageOrSize: null,
    pricePiasters: 89900,
    stock: 0,
    thumbnailPath: 'appliances/kettle/1.png',
    imagePaths: List<String>.of(imagePaths),
  );
}

ProductVariantListing _variantListing({
  String productName = 'Galaxy S24 Ultra 5G',
}) {
  return ProductVariantListing(
    id: _variantId,
    productId: _productId,
    productName: productName,
    color: 'Titanium Gray',
    storageOrSize: '256 GB',
    pricePiasters: 4899000,
    stock: 24,
    thumbnailPath: 'phones/galaxy-s24-ultra-5g/titanium-gray/1.png',
    imagePaths: const [
      'phones/galaxy-s24-ultra-5g/titanium-gray/1.png',
      'phones/galaxy-s24-ultra-5g/titanium-gray/2.png',
    ],
  );
}

ProductVariant _colorOnly() {
  return ProductVariant(
    id: _otherVariantId,
    productId: _productId,
    color: 'Black',
    storageOrSize: null,
    pricePiasters: 129900,
    stock: 4,
    thumbnailPath: 'phones/nokia-g22/black/1.png',
    imagePaths: List<String>.of(const [
      'phones/nokia-g22/black/1.png',
      'phones/nokia-g22/black/2.png',
    ]),
  );
}

Product _product({
  Map<String, String> specs = const {'Display': '6.8"', 'Battery': '5000 mAh'},
  List<ProductVariant>? variants,
}) {
  return Product(
    id: _productId,
    categoryId: _phonesId,
    name: 'Galaxy S24 Ultra 5G',
    description: 'Titanium flagship.',
    specs: Map<String, String>.of(specs),
    rating: const ProductRating(average: 4.8, count: 128),
    createdAt: DateTime.utc(2026, 6, 17, 17),
    variants: List<ProductVariant>.of(variants ?? [_noOption(), _colorOnly()]),
  );
}
