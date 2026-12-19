import 'package:boson/features/orders/data/datasources/supabase_order_data_source.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('decodeCartTotal', () {
    test('accepts a one-object array', () {
      final row = decodeCartTotal([
        {'subtotal': 0, 'shipping': 0, 'total': 0},
      ]);

      expect(row, {'subtotal': 0, 'shipping': 0, 'total': 0});
    });

    test('rejects a map', () {
      expect(
        () => decodeCartTotal({'subtotal': 0, 'shipping': 0, 'total': 0}),
        _cartTotal,
      );
    });

    test('rejects an empty list', () {
      expect(() => decodeCartTotal(const <Object?>[]), _cartTotal);
    });

    test('rejects two rows', () {
      expect(
        () => decodeCartTotal([
          {'subtotal': 0, 'shipping': 0, 'total': 0},
          {'subtotal': 1, 'shipping': 0, 'total': 1},
        ]),
        _cartTotal,
      );
    });

    test('rejects null', () {
      expect(() => decodeCartTotal(null), _cartTotal);
    });

    test('rejects a non-object element', () {
      expect(() => decodeCartTotal(['total']), _cartTotal);
    });

    test('rejects a non-string key', () {
      expect(
        () => decodeCartTotal([
          <Object?, Object?>{1: 0},
        ]),
        _cartTotal,
      );
    });
  });

  group('decodeOrderId', () {
    test('accepts an order uuid', () {
      expect(
        decodeOrderId('a6000000-0000-4000-8000-000000000001'),
        'a6000000-0000-4000-8000-000000000001',
      );
    });

    test('rejects a non-uuid', () {
      expect(() => decodeOrderId('not-a-uuid'), _orderId);
    });

    test('rejects a non-string', () {
      expect(() => decodeOrderId(1), _orderId);
    });
  });
}

final Matcher _cartTotal = throwsA(
  isA<FormatException>().having(
    (error) => error.message,
    'message',
    'cart_total',
  ),
);

final Matcher _orderId = throwsA(
  isA<FormatException>().having((error) => error.message, 'message', 'id'),
);
