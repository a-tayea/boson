import 'package:boson/features/catalog/domain/entities/product_variant.dart';
import 'package:boson/features/catalog/domain/product_offer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  ProductVariant variant({
    required String id,
    required int pricePiasters,
    int stock = 1,
    String? thumbnailPath,
    List<String> imagePaths = const [],
  }) {
    return ProductVariant(
      id: id,
      productId: 'product-1',
      color: null,
      storageOrSize: null,
      pricePiasters: pricePiasters,
      stock: stock,
      thumbnailPath: thumbnailPath,
      imagePaths: imagePaths,
    );
  }

  test('uses the cheapest variant, then the smaller id', () {
    final offer = productOffer([
      variant(id: 'b', pricePiasters: 200, imagePaths: const ['expensive.png']),
      variant(
        id: 'b',
        pricePiasters: 100,
        thumbnailPath: 'thumb.png',
        imagePaths: const ['hero.png', 'second.png'],
      ),
      variant(
        id: 'a',
        pricePiasters: 100,
        stock: 0,
        imagePaths: const ['tied.png'],
      ),
    ]);

    expect(
      offer,
      const ProductOffer(
        minPricePiasters: 100,
        inStock: true,
        heroPath: 'tied.png',
      ),
    );
  });

  test('uses the thumbnail when the cheapest variant has no images', () {
    final offer = productOffer([
      variant(id: 'b', pricePiasters: 50, imagePaths: const ['other.png']),
      variant(id: 'a', pricePiasters: 40, thumbnailPath: 'thumb.png'),
    ]);

    expect(offer.heroPath, 'thumb.png');
    expect(offer.minPricePiasters, 40);
  });

  test('is out of stock when every variant has no units', () {
    final offer = productOffer([
      variant(id: 'a', pricePiasters: 40, stock: 0),
      variant(id: 'b', pricePiasters: 50, stock: 0),
    ]);

    expect(offer.inStock, isFalse);
  });

  test('an empty variant list has no price, stock, or hero', () {
    expect(
      productOffer(const []),
      const ProductOffer(
        minPricePiasters: null,
        inStock: false,
        heroPath: null,
      ),
    );
  });
}
