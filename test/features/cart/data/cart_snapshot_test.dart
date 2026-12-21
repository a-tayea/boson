import 'package:boson/features/cart/data/datasources/supabase_cart_data_source.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('decodeCartSnapshot', () {
    test('accepts an empty list', () {
      expect(decodeCartSnapshot(const <Object?>[]), isEmpty);
    });

    test('accepts a list of string-keyed maps', () {
      final rows = decodeCartSnapshot([
        {'variant_id': 'a'},
        {'variant_id': 'b'},
      ]);

      expect(rows, [
        {'variant_id': 'a'},
        {'variant_id': 'b'},
      ]);
    });

    test('rejects a map', () {
      expect(() => decodeCartSnapshot({'cart': []}), _cart);
    });

    test('rejects null', () {
      expect(() => decodeCartSnapshot(null), _cart);
    });

    test('rejects a non-object element', () {
      expect(() => decodeCartSnapshot(['line']), _cart);
    });

    test('rejects a non-string key', () {
      expect(
        () => decodeCartSnapshot([
          <Object?, Object?>{1: 'a'},
        ]),
        _cart,
      );
    });
  });

  group('decodeMergeGuestCart', () {
    test('reads cart, adjusted, and removed', () {
      final decoded = decodeMergeGuestCart({
        'cart': [
          {'variant_id': 'a'},
        ],
        'adjusted': [
          {'variant_id': 'a', 'requested': 8, 'applied': 4},
        ],
        'removed': [
          {'variant_id': 'b', 'reason': 'unavailable'},
        ],
      });

      expect(decoded['cart'], [
        {'variant_id': 'a'},
      ]);
      expect(decoded['adjusted'], [
        {'variant_id': 'a', 'requested': 8, 'applied': 4},
      ]);
      expect(decoded['removed'], [
        {'variant_id': 'b', 'reason': 'unavailable'},
      ]);
    });

    test('accepts empty adjusted and removed lists', () {
      final decoded = decodeMergeGuestCart({
        'cart': <Object?>[],
        'adjusted': <Object?>[],
        'removed': <Object?>[],
      });

      expect(decoded['cart'], isEmpty);
      expect(decoded['adjusted'], isEmpty);
      expect(decoded['removed'], isEmpty);
    });

    test('rejects a list', () {
      expect(() => decodeMergeGuestCart(const <Object?>[]), _merge);
    });

    test('rejects a missing key', () {
      expect(
        () => decodeMergeGuestCart({
          'cart': <Object?>[],
          'adjusted': <Object?>[],
        }),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects a non-object adjusted row', () {
      expect(
        () => decodeMergeGuestCart({
          'cart': <Object?>[],
          'adjusted': ['row'],
          'removed': <Object?>[],
        }),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            'adjusted',
          ),
        ),
      );
    });
  });
}

final Matcher _cart = throwsA(
  isA<FormatException>().having((error) => error.message, 'message', 'cart'),
);

final Matcher _merge = throwsA(
  isA<FormatException>().having((error) => error.message, 'message', 'merge'),
);
