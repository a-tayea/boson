import 'package:boson/features/catalog/domain/entities/product_variant.dart';
import 'package:boson/features/catalog/domain/variant_selection.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  ProductVariant variant({
    required String id,
    required int pricePiasters,
    int stock = 1,
    String? color,
    String? storageOrSize,
    String? thumbnailPath,
    List<String> imagePaths = const [],
  }) {
    return ProductVariant(
      id: id,
      productId: 'product-1',
      color: color,
      storageOrSize: storageOrSize,
      pricePiasters: pricePiasters,
      stock: stock,
      thumbnailPath: thumbnailPath,
      imagePaths: imagePaths,
    );
  }

  void expectAxesMatch(VariantSelection selection) {
    expect(selection.color, selection.variant?.color);
    expect(selection.storageOrSize, selection.variant?.storageOrSize);
  }

  group('resolveVariantSelection', () {
    test('selects the cheapest in-stock variant, then the lower id', () {
      final gray256 = variant(
        id: 'a',
        color: 'Titanium Gray',
        storageOrSize: '256 GB',
        pricePiasters: 100,
        stock: 24,
      );
      final black256 = variant(
        id: 'b',
        color: 'Titanium Black',
        storageOrSize: '256 GB',
        pricePiasters: 100,
        stock: 16,
      );
      final gray512 = variant(
        id: 'c',
        color: 'Titanium Gray',
        storageOrSize: '512 GB',
        pricePiasters: 200,
        stock: 18,
      );
      final black512 = variant(
        id: 'd',
        color: 'Titanium Black',
        storageOrSize: '512 GB',
        pricePiasters: 250,
        stock: 3,
      );
      final variants = [black256, black512, gray512, gray256];

      final selection = resolveVariantSelection(variants);

      expect(selection.variant, gray256);
      expectAxesMatch(selection);
      expect(selection.hasChoice, isTrue);
      expect(selection.colors, [
        const VariantOption(value: 'Titanium Gray', isEnabled: true),
        const VariantOption(value: 'Titanium Black', isEnabled: true),
      ]);
      expect(selection.sizes, [
        const VariantOption(value: '256 GB', isEnabled: true),
        const VariantOption(value: '512 GB', isEnabled: true),
      ]);
      expect(variants.map((item) => item.id), ['b', 'd', 'c', 'a']);
    });

    test('does not default to a cheaper out-of-stock color', () {
      final midnight = variant(
        id: 'a',
        color: 'Midnight Black',
        storageOrSize: '128 GB',
        pricePiasters: 100,
        stock: 0,
      );
      final cyan128 = variant(
        id: 'b',
        color: 'Cyan',
        storageOrSize: '128 GB',
        pricePiasters: 200,
        stock: 15,
      );
      final cyan256 = variant(
        id: 'c',
        color: 'Cyan',
        storageOrSize: '256 GB',
        pricePiasters: 300,
        stock: 12,
      );

      final selection = resolveVariantSelection([midnight, cyan256, cyan128]);

      expect(selection.variant, cyan128);
      expectAxesMatch(selection);
      expect(selection.colors, [
        const VariantOption(value: 'Midnight Black', isEnabled: false),
        const VariantOption(value: 'Cyan', isEnabled: true),
      ]);
      expect(selection.sizes, [
        const VariantOption(value: '128 GB', isEnabled: true),
        const VariantOption(value: '256 GB', isEnabled: true),
      ]);
    });

    test('defaults to the cheapest variant when every row is out of stock', () {
      final steel = variant(
        id: 'a',
        color: 'Brushed Steel',
        pricePiasters: 100,
        stock: 0,
      );
      final black = variant(
        id: 'b',
        color: 'Matte Black',
        pricePiasters: 100,
        stock: 0,
      );

      final selection = resolveVariantSelection([black, steel]);

      expect(selection.variant, steel);
      expectAxesMatch(selection);
      expect(selection.hasChoice, isTrue);
      expect(selection.colors, [
        const VariantOption(value: 'Brushed Steel', isEnabled: false),
        const VariantOption(value: 'Matte Black', isEnabled: false),
      ]);
      expect(selection.sizes, isEmpty);
      expect(stockLabelFor(selection.variant!.stock), StockLabel.outOfStock);
      expect(selectableQuantityLimit(selection.variant!.stock), 0);
    });

    test('a rejected color is not selected when every row is out of stock', () {
      final steel = variant(
        id: 'a',
        color: 'Brushed Steel',
        pricePiasters: 100,
        stock: 0,
      );
      final black = variant(
        id: 'b',
        color: 'Matte Black',
        pricePiasters: 100,
        stock: 0,
      );

      final selection = resolveVariantSelection(
        [black, steel],
        color: 'Matte Black',
        storageOrSize: '1.7 L',
      );

      expect(selection.variant, steel);
      expectAxesMatch(selection);
      expect(selection.color, isNot('Matte Black'));
      expect(selection.storageOrSize, isNull);
    });

    test('snaps a missing size to the first in-stock size of that color', () {
      final white7 = variant(
        id: 'a',
        color: 'White',
        storageOrSize: '7 kg',
        pricePiasters: 100,
        stock: 11,
      );
      final white8 = variant(
        id: 'b',
        color: 'White',
        storageOrSize: '8 kg',
        pricePiasters: 200,
        stock: 8,
      );
      final silver7 = variant(
        id: 'c',
        color: 'Silver',
        storageOrSize: '7 kg',
        pricePiasters: 150,
        stock: 7,
      );

      final selection = resolveVariantSelection(
        [white8, silver7, white7],
        color: 'Silver',
        storageOrSize: '8 kg',
      );

      expect(selection.variant, silver7);
      expectAxesMatch(selection);
      expect(selection.storageOrSize, isNot('8 kg'));
      expect(selection.colors, [
        const VariantOption(value: 'White', isEnabled: true),
        const VariantOption(value: 'Silver', isEnabled: true),
      ]);
      expect(selection.sizes, [
        const VariantOption(value: '7 kg', isEnabled: true),
        const VariantOption(value: '8 kg', isEnabled: false),
      ]);
    });

    test('keeps the default when the requested color has no stock', () {
      final midnight = variant(
        id: 'a',
        color: 'Midnight Black',
        storageOrSize: '128 GB',
        pricePiasters: 100,
        stock: 0,
      );
      final cyan128 = variant(
        id: 'b',
        color: 'Cyan',
        storageOrSize: '128 GB',
        pricePiasters: 200,
        stock: 15,
      );
      final variants = [midnight, cyan128];

      final selection = resolveVariantSelection(
        variants,
        color: 'Midnight Black',
        storageOrSize: '256 GB',
      );

      expect(selection.variant, resolveVariantSelection(variants).variant);
      expectAxesMatch(selection);
      expect(selection.color, 'Cyan');
      expect(selection.storageOrSize, '128 GB');
    });

    test('shows an out-of-stock pair as disabled', () {
      final blue256 = variant(
        id: 'a',
        color: 'Blue',
        storageOrSize: '256 GB',
        pricePiasters: 500,
        stock: 0,
      );
      final blue512 = variant(
        id: 'b',
        color: 'Blue',
        storageOrSize: '512 GB',
        pricePiasters: 200,
        stock: 3,
      );
      final white256 = variant(
        id: 'c',
        color: 'White',
        storageOrSize: '256 GB',
        pricePiasters: 100,
        stock: 10,
      );

      final selection = resolveVariantSelection(
        [white256, blue256, blue512],
        color: 'Blue',
        storageOrSize: '512 GB',
      );

      expect(selection.variant, blue512);
      expectAxesMatch(selection);
      expect(selection.sizes, [
        const VariantOption(value: '256 GB', isEnabled: false),
        const VariantOption(value: '512 GB', isEnabled: true),
      ]);
    });

    test('skips an out-of-stock size and stays on the requested color', () {
      final blue256 = variant(
        id: 'a',
        color: 'Blue',
        storageOrSize: '256 GB',
        pricePiasters: 500,
        stock: 0,
      );
      final blue512 = variant(
        id: 'b',
        color: 'Blue',
        storageOrSize: '512 GB',
        pricePiasters: 200,
        stock: 3,
      );
      final white256 = variant(
        id: 'c',
        color: 'White',
        storageOrSize: '256 GB',
        pricePiasters: 100,
        stock: 10,
      );

      final selection = resolveVariantSelection(
        [white256, blue256, blue512],
        color: 'Blue',
        storageOrSize: '256 GB',
      );

      expect(selection.variant, blue512);
      expectAxesMatch(selection);
      expect(selection.color, 'Blue');
      expect(selection.storageOrSize, isNot('256 GB'));
    });

    test('snaps to the earliest in-stock chip, not the lowest id', () {
      final redMedium = variant(
        id: 'a',
        color: 'Red',
        storageOrSize: 'M',
        pricePiasters: 100,
        stock: 0,
      );
      final blueSmall = variant(
        id: 'b',
        color: 'Blue',
        storageOrSize: 'S',
        pricePiasters: 300,
        stock: 5,
      );
      final blueMedium = variant(
        id: 'c',
        color: 'Blue',
        storageOrSize: 'M',
        pricePiasters: 100,
        stock: 5,
      );

      final selection = resolveVariantSelection(
        [blueSmall, redMedium, blueMedium],
        color: 'Blue',
        storageOrSize: 'L',
      );

      expect(selection.variant, blueMedium);
      expectAxesMatch(selection);
      expect(selection.storageOrSize, isNot('S'));
      expect(selection.storageOrSize, isNot('L'));
    });

    test('keeps the color when another in-stock size is requested', () {
      final gray256 = variant(
        id: 'a',
        color: 'Titanium Gray',
        storageOrSize: '256 GB',
        pricePiasters: 100,
        stock: 24,
      );
      final gray512 = variant(
        id: 'b',
        color: 'Titanium Gray',
        storageOrSize: '512 GB',
        pricePiasters: 200,
        stock: 18,
      );

      final selection = resolveVariantSelection(
        [gray256, gray512],
        color: 'Titanium Gray',
        storageOrSize: '512 GB',
      );

      expect(selection.variant, gray512);
      expectAxesMatch(selection);
      expect(selection.color, 'Titanium Gray');
    });

    test('a null color uses the default size, not the requested one', () {
      final gray256 = variant(
        id: 'a',
        color: 'Titanium Gray',
        storageOrSize: '256 GB',
        pricePiasters: 100,
        stock: 24,
      );
      final gray512 = variant(
        id: 'b',
        color: 'Titanium Gray',
        storageOrSize: '512 GB',
        pricePiasters: 200,
        stock: 18,
      );

      final selection = resolveVariantSelection([
        gray512,
        gray256,
      ], storageOrSize: '512 GB');

      expect(selection.variant, gray256);
      expectAxesMatch(selection);
      expect(selection.storageOrSize, isNot('512 GB'));
    });

    test('shows color chips only when no variant has a size', () {
      final steel = variant(
        id: 'a',
        color: 'Brushed Steel',
        pricePiasters: 100,
        stock: 4,
      );
      final black = variant(
        id: 'b',
        color: 'Matte Black',
        pricePiasters: 120,
        stock: 2,
      );

      final selection = resolveVariantSelection([black, steel]);

      expect(selection.variant, steel);
      expectAxesMatch(selection);
      expect(selection.hasChoice, isTrue);
      expect(selection.sizes, isEmpty);
      expect(selection.colors, [
        const VariantOption(value: 'Brushed Steel', isEnabled: true),
        const VariantOption(value: 'Matte Black', isEnabled: true),
      ]);
    });

    test('shows size chips only when no variant has a color', () {
      final seven = variant(
        id: 'a',
        storageOrSize: '7 kg',
        pricePiasters: 200,
        stock: 4,
      );
      final eight = variant(
        id: 'b',
        storageOrSize: '8 kg',
        pricePiasters: 100,
        stock: 6,
      );

      final selection = resolveVariantSelection([
        eight,
        seven,
      ], storageOrSize: '7 kg');

      expect(selection.variant, seven);
      expectAxesMatch(selection);
      expect(selection.hasChoice, isTrue);
      expect(selection.colors, isEmpty);
      expect(selection.sizes, [
        const VariantOption(value: '7 kg', isEnabled: true),
        const VariantOption(value: '8 kg', isEnabled: true),
      ]);
    });

    test('shows an axis that has a single value', () {
      final small = variant(
        id: 'a',
        color: 'Black',
        storageOrSize: '128 GB',
        pricePiasters: 100,
        stock: 5,
      );
      final large = variant(
        id: 'b',
        color: 'Black',
        storageOrSize: '256 GB',
        pricePiasters: 180,
        stock: 5,
      );

      final selection = resolveVariantSelection([large, small]);

      expect(selection.hasChoice, isTrue);
      expectAxesMatch(selection);
      expect(selection.colors, [
        const VariantOption(value: 'Black', isEnabled: true),
      ]);
      expect(selection.sizes, hasLength(2));
    });

    test('hides the selector when there is one variant', () {
      final only = variant(
        id: 'a',
        color: 'Titanium Gray',
        storageOrSize: '256 GB',
        pricePiasters: 100,
        stock: 4,
      );

      final selection = resolveVariantSelection([only]);

      expect(selection.hasChoice, isFalse);
      expect(selection.variant, only);
      expectAxesMatch(selection);
    });

    test('hides the selector when no variant has an axis', () {
      final lower = variant(id: 'a', pricePiasters: 100, stock: 4);
      final higher = variant(id: 'b', pricePiasters: 100, stock: 9);

      final selection = resolveVariantSelection([higher, lower]);

      expect(selection.variant, lower);
      expectAxesMatch(selection);
      expect(selection.hasChoice, isFalse);
      expect(selection.colors, isEmpty);
      expect(selection.sizes, isEmpty);
    });

    test('an empty variant list has no selection', () {
      final selection = resolveVariantSelection(const []);

      expect(selection.variant, isNull);
      expect(selection.colors, isEmpty);
      expect(selection.sizes, isEmpty);
      expect(selection.hasChoice, isFalse);
      expectAxesMatch(selection);
      expect(stockLabelFor(0), StockLabel.outOfStock);
    });
  });

  group('variantHeroPath', () {
    test('uses the first image when the variant has one', () {
      expect(
        variantHeroPath(
          variant(
            id: 'a',
            pricePiasters: 100,
            thumbnailPath: 'thumb.png',
            imagePaths: const ['hero.png', 'second.png'],
          ),
        ),
        'hero.png',
      );
    });

    test('uses the thumbnail when the variant has no images', () {
      expect(
        variantHeroPath(
          variant(id: 'a', pricePiasters: 40, thumbnailPath: 'thumb.png'),
        ),
        'thumb.png',
      );
    });

    test('has no hero when the variant has no image', () {
      expect(variantHeroPath(variant(id: 'a', pricePiasters: 40)), isNull);
    });
  });

  group('variantImagePaths', () {
    test('keeps every stored image in order', () {
      expect(
        variantImagePaths(
          variant(
            id: 'a',
            pricePiasters: 100,
            thumbnailPath: 'thumb.png',
            imagePaths: const ['hero.png', 'second.png'],
          ),
        ),
        ['hero.png', 'second.png'],
      );
    });

    test('uses the thumbnail when the variant has no images', () {
      expect(
        variantImagePaths(
          variant(id: 'a', pricePiasters: 40, thumbnailPath: 'thumb.png'),
        ),
        ['thumb.png'],
      );
    });

    test('is empty when the variant has no image', () {
      expect(variantImagePaths(variant(id: 'a', pricePiasters: 40)), isEmpty);
    });
  });

  group('stockLabelFor', () {
    test('maps 0, 1, 5, and 6 onto out, low, low, and in', () {
      expect(stockLabelFor(0), StockLabel.outOfStock);
      expect(stockLabelFor(1), StockLabel.lowStock);
      expect(stockLabelFor(5), StockLabel.lowStock);
      expect(stockLabelFor(6), StockLabel.inStock);
    });
  });

  group('selectableQuantityLimit', () {
    test('caps a positive stock at 10 and uses 0 when none are available', () {
      expect(selectableQuantityLimit(0), 0);
      expect(selectableQuantityLimit(1), 1);
      expect(selectableQuantityLimit(10), 10);
      expect(selectableQuantityLimit(11), 10);
    });
  });
}
