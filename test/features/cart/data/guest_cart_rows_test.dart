import 'package:boson/features/cart/data/models/guest_cart_rows.dart';
import 'package:boson/features/cart/domain/entities/guest_cart_item.dart';
import 'package:flutter_test/flutter_test.dart';

const _variantId = 'a3000000-0000-4000-8000-000000000001';
const _secondVariantId = 'a3000000-0000-4000-8000-000000000002';

void main() {
  group('decodeGuestCartPayload', () {
    test('reads a missing payload as an empty cart', () {
      final decoded = decodeGuestCartPayload(null);

      expect(decoded.items, isEmpty);
      expect(decoded.needsRepair, isFalse);
    });

    test('reads stored items in order', () {
      final decoded = decodeGuestCartPayload(
        '[{"variant_id":"$_variantId","qty":2},'
        '{"variant_id":"$_secondVariantId","qty":1}]',
      );

      expect(decoded.items, [
        const GuestCartItem(variantId: _variantId, qty: 2),
        const GuestCartItem(variantId: _secondVariantId, qty: 1),
      ]);
      expect(decoded.needsRepair, isFalse);
    });

    test('drops corrupt JSON without throwing', () {
      final decoded = decodeGuestCartPayload('{');

      expect(decoded.items, isEmpty);
      expect(decoded.needsRepair, isTrue);
    });

    test('drops a non-array payload without throwing', () {
      final decoded = decodeGuestCartPayload('{"variant_id":"$_variantId"}');

      expect(decoded.items, isEmpty);
      expect(decoded.needsRepair, isTrue);
    });

    test('keeps usable items and drops a bad element', () {
      final decoded = decodeGuestCartPayload(
        '[{"variant_id":"$_variantId","qty":2},'
        '{"variant_id":"not-a-uuid","qty":1},'
        '{"variant_id":"$_secondVariantId","qty":4}]',
      );

      expect(decoded.items, [
        const GuestCartItem(variantId: _variantId, qty: 2),
        const GuestCartItem(variantId: _secondVariantId, qty: 4),
      ]);
      expect(decoded.needsRepair, isTrue);
    });

    test('collapses duplicate ids to the maximum quantity', () {
      final decoded = decodeGuestCartPayload(
        '[{"variant_id":"$_variantId","qty":2},'
        '{"variant_id":"$_variantId","qty":5}]',
      );

      expect(decoded.items, [
        const GuestCartItem(variantId: _variantId, qty: 5),
      ]);
      expect(decoded.needsRepair, isTrue);
    });

    test('drops a quantity that is not an int from 1 to 10', () {
      final decoded = decodeGuestCartPayload(
        '[{"variant_id":"$_variantId","qty":2.0},'
        '{"variant_id":"$_secondVariantId","qty":11}]',
      );

      expect(decoded.items, isEmpty);
      expect(decoded.needsRepair, isTrue);
    });
  });

  group('encodeGuestCartPayload', () {
    test('writes variant_id and qty', () {
      expect(
        encodeGuestCartPayload(const [
          GuestCartItem(variantId: _variantId, qty: 2),
        ]),
        '[{"variant_id":"$_variantId","qty":2}]',
      );
    });

    test('rejects a quantity outside 1 to 10', () {
      expect(
        () => encodeGuestCartPayload(const [
          GuestCartItem(variantId: _variantId, qty: 0),
        ]),
        throwsArgumentError,
      );
    });
  });
}
