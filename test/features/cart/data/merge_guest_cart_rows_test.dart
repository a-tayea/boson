import 'package:boson/features/cart/data/models/merge_guest_cart_rows.dart';
import 'package:boson/features/cart/domain/entities/guest_cart_merge_result.dart';
import 'package:flutter_test/flutter_test.dart';

const _variantId = 'a3000000-0000-4000-8000-000000000001';

void main() {
  group('parseGuestCartMergeAdjustment', () {
    test('reads variant, requested, and applied', () {
      final adjustment = parseGuestCartMergeAdjustment({
        'variant_id': _variantId,
        'requested': 8,
        'applied': 4,
      });

      expect(
        adjustment,
        const GuestCartMergeAdjustment(
          variantId: _variantId,
          requested: 8,
          applied: 4,
        ),
      );
    });

    test('rejects a missing applied quantity', () {
      expect(
        () => parseGuestCartMergeAdjustment({
          'variant_id': _variantId,
          'requested': 8,
        }),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            'applied',
          ),
        ),
      );
    });
  });

  group('parseGuestCartMergeRemoval', () {
    test('reads unavailable and out of stock', () {
      expect(
        parseGuestCartMergeRemoval({
          'variant_id': _variantId,
          'reason': 'unavailable',
        }).reason,
        GuestCartMergeRemovalReason.unavailable,
      );
      expect(
        parseGuestCartMergeRemoval({
          'variant_id': _variantId,
          'reason': 'out_of_stock',
        }).reason,
        GuestCartMergeRemovalReason.outOfStock,
      );
    });

    test('rejects an unknown reason', () {
      expect(
        () => parseGuestCartMergeRemoval({
          'variant_id': _variantId,
          'reason': 'missing',
        }),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            'reason',
          ),
        ),
      );
    });
  });
}
