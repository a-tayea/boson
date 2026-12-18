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
}

final Matcher _cart = throwsA(
  isA<FormatException>().having((error) => error.message, 'message', 'cart'),
);
