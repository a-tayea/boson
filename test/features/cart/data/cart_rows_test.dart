import 'package:boson/features/cart/data/models/cart_rows.dart';
import 'package:flutter_test/flutter_test.dart';

const _lineId = 'a4000000-0000-4000-8000-000000000001';
const _variantId = 'a3000000-0000-4000-8000-000000000001';
const _productId = 'a2000000-0000-4000-8000-000000000001';

void main() {
  group('parseCartLine', () {
    test('reads a cart line', () {
      final line = parseCartLine(_lineRow());

      expect(line.id, _lineId);
      expect(line.createdAt, DateTime.utc(2026, 6, 17, 17));
      expect(line.createdAt.isUtc, isTrue);
      expect(line.variantId, _variantId);
      expect(line.productId, _productId);
      expect(line.quantity, 2);
      expect(line.unitPricePiasters, 4899000);
      expect(line.name, 'Galaxy S24 Ultra 5G');
      expect(line.color, 'Titanium Gray');
      expect(line.storageOrSize, '256 GB');
      expect(
        line.thumbnailPath,
        'phones/galaxy-s24-ultra-5g/titanium-gray/1.png',
      );
      expect(line.stock, 4);
      expect(line.isAvailable, isTrue);
      expect(line.isShort, isTrue);
    });

    test('reads null color, size, and thumbnail', () {
      final line = parseCartLine(
        _lineRow(color: null, storageOrSize: null, thumbnailPath: null),
      );

      expect(line.color, isNull);
      expect(line.storageOrSize, isNull);
      expect(line.thumbnailPath, isNull);
    });

    test('reads an unavailable out-of-stock line', () {
      final line = parseCartLine(
        _lineRow(stock: 0, isAvailable: false, isShort: true),
      );

      expect(line.stock, 0);
      expect(line.isAvailable, isFalse);
      expect(line.isShort, isTrue);
    });

    test('accepts an uppercase id', () {
      final line = parseCartLine(
        _lineRow(variantId: 'A3000000-0000-4000-8000-000000000001'),
      );

      expect(line.variantId, 'A3000000-0000-4000-8000-000000000001');
    });

    test('rejects an id with a missing hyphen', () {
      expect(
        () => parseCartLine(
          _lineRow(variantId: 'a3000000000040008000000000000001'),
        ),
        _column('variant_id'),
      );
    });

    test('converts an explicit offset to UTC', () {
      final line = parseCartLine(
        _lineRow(createdAt: '2026-06-17T19:00:00+02:00'),
      );

      expect(line.createdAt, DateTime.utc(2026, 6, 17, 17));
      expect(line.createdAt.isUtc, isTrue);
    });

    test('rejects a timestamp without a timezone', () {
      expect(
        () => parseCartLine(_lineRow(createdAt: '2026-06-17T17:00:00')),
        _column('created_at'),
      );
    });

    test('rejects a quantity outside 1 to 10', () {
      expect(() => parseCartLine(_lineRow(quantity: 0)), _column('quantity'));
      expect(() => parseCartLine(_lineRow(quantity: 11)), _column('quantity'));
    });

    test('rejects a quantity that is not an int', () {
      expect(() => parseCartLine(_lineRow(quantity: 2.0)), _column('quantity'));
    });

    test('rejects a blank name', () {
      expect(() => parseCartLine(_lineRow(name: '')), _column('name'));
    });

    test('rejects a whitespace-only color', () {
      expect(() => parseCartLine(_lineRow(color: '   ')), _column('color'));
    });

    test('trims a thumbnail and keeps the relative key', () {
      final line = parseCartLine(_lineRow(thumbnailPath: ' phones/a.png '));

      expect(line.thumbnailPath, 'phones/a.png');
    });

    test('rejects an empty thumbnail', () {
      expect(
        () => parseCartLine(_lineRow(thumbnailPath: '')),
        _column('thumbnail_path'),
      );
    });

    test('rejects a whitespace-only thumbnail', () {
      expect(
        () => parseCartLine(_lineRow(thumbnailPath: '   ')),
        _column('thumbnail_path'),
      );
    });

    test('rejects a thumbnail path with a leading slash', () {
      expect(
        () => parseCartLine(_lineRow(thumbnailPath: '/phones/a.png')),
        _column('thumbnail_path'),
      );
    });

    test('rejects an absolute thumbnail path', () {
      expect(
        () =>
            parseCartLine(_lineRow(thumbnailPath: 'https://cdn.example/a.png')),
        _column('thumbnail_path'),
      );
    });
  });
}

Matcher _column(String name) {
  return throwsA(
    isA<FormatException>().having((error) => error.message, 'message', name),
  );
}

Map<String, dynamic> _lineRow({
  String variantId = _variantId,
  String createdAt = '2026-06-17T17:00:00Z',
  Object? quantity = 2,
  String name = 'Galaxy S24 Ultra 5G',
  Object? color = 'Titanium Gray',
  Object? storageOrSize = '256 GB',
  Object? thumbnailPath = 'phones/galaxy-s24-ultra-5g/titanium-gray/1.png',
  int stock = 4,
  bool isAvailable = true,
  bool isShort = true,
}) {
  return {
    'id': _lineId,
    'created_at': createdAt,
    'variant_id': variantId,
    'product_id': _productId,
    'quantity': quantity,
    'unit_price_piasters': 4899000,
    'name': name,
    'color': color,
    'storage_or_size': storageOrSize,
    'thumbnail_path': thumbnailPath,
    'stock': stock,
    'is_available': isAvailable,
    'is_short': isShort,
  };
}
