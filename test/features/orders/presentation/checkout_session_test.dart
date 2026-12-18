import 'package:boson/core/error/failure.dart';
import 'package:boson/features/orders/domain/entities/cart_total.dart';
import 'package:boson/features/orders/presentation/bloc/order_state.dart';
import 'package:boson/features/orders/presentation/checkout_session.dart';
import 'package:boson/features/profile/domain/entities/profile.dart';
import 'package:flutter_test/flutter_test.dart';

const _total = CartTotal(subtotal: 40000, shipping: 5000, total: 45000);
const _profile = Profile(
  id: 'alice',
  fullName: null,
  phone: '+201012345678',
  addressLine: '14 El Tahrir',
  city: 'Giza',
  area: null,
);

void main() {
  group('checkoutLeaveAllowed', () {
    test('blocks leave only while placing', () {
      expect(
        checkoutLeaveAllowed(
          const OrderPlacing(idempotencyKey: 'key', total: _total),
        ),
        isFalse,
      );
      expect(
        checkoutLeaveAllowed(
          const OrderPlacing(
            idempotencyKey: 'key',
            total: _total,
            uncertain: true,
          ),
        ),
        isFalse,
      );
      expect(
        checkoutLeaveAllowed(
          const OrderCheckoutReady(idempotencyKey: 'key', total: _total),
        ),
        isTrue,
      );
      expect(
        checkoutLeaveAllowed(
          const OrderPlaceFailure(
            idempotencyKey: 'key',
            failure: NetworkFailure(),
            uncertain: true,
          ),
        ),
        isTrue,
      );
      expect(checkoutLeaveAllowed(const OrderPlaceSuccess('order')), isTrue);
    });
  });

  group('canPlaceNormalOrder', () {
    bool place({
      bool cartReady = true,
      bool cartEmpty = false,
      bool reconciling = false,
      bool lineBlocked = false,
      int? totalPiasters = 45000,
      bool fieldsValid = true,
      bool saving = false,
      bool placing = false,
    }) {
      return canPlaceNormalOrder(
        cartReady: cartReady,
        cartEmpty: cartEmpty,
        reconciling: reconciling,
        lineBlocked: lineBlocked,
        totalPiasters: totalPiasters,
        fieldsValid: fieldsValid,
        saving: saving,
        placing: placing,
      );
    }

    test('allows a ready cart with a positive total and valid fields', () {
      expect(place(), isTrue);
    });

    test('blocks an empty cart, a zero total, and a blocked line', () {
      expect(place(cartEmpty: true), isFalse);
      expect(place(totalPiasters: 0), isFalse);
      expect(place(totalPiasters: null), isFalse);
      expect(place(lineBlocked: true), isFalse);
      expect(place(cartReady: false), isFalse);
      expect(place(reconciling: true), isFalse);
    });

    test('blocks invalid fields and an in-flight save or place', () {
      expect(place(fieldsValid: false), isFalse);
      expect(place(saving: true), isFalse);
      expect(place(placing: true), isFalse);
    });
  });

  group('canRetryUncertainPlace', () {
    test('stays available when the normal gates would fail', () {
      expect(canRetryUncertainPlace(uncertain: true, placing: false), isTrue);
      expect(canRetryUncertainPlace(uncertain: true, placing: true), isFalse);
      expect(canRetryUncertainPlace(uncertain: false, placing: false), isFalse);
    });
  });

  group('checkout fields', () {
    test('accepts a local mobile and a canonical mobile', () {
      expect(
        checkoutFieldsValid(
          phone: '010 1234-5678',
          addressLine: '14 El Tahrir',
          city: 'Giza',
          area: '',
        ),
        isTrue,
      );
      expect(
        checkoutFieldsValid(
          phone: '+201012345678',
          addressLine: '14 El Tahrir',
          city: 'Giza',
          area: 'Dokki',
        ),
        isTrue,
      );
    });

    test('rejects a blank city, a bad phone, and an over-long area', () {
      expect(
        checkoutFieldsValid(
          phone: '+201012345678',
          addressLine: '14 El Tahrir',
          city: ' ',
          area: '',
        ),
        isFalse,
      );
      expect(
        checkoutFieldsValid(
          phone: '123',
          addressLine: '14 El Tahrir',
          city: 'Giza',
          area: '',
        ),
        isFalse,
      );
      expect(
        checkoutFieldsValid(
          phone: '+201012345678',
          addressLine: '14 El Tahrir',
          city: 'Giza',
          area: 'a' * 101,
        ),
        isFalse,
      );
    });

    test('matches a saved profile after normalization', () {
      expect(
        deliveryMatchesSavedProfile(
          profile: _profile,
          phone: '01012345678',
          addressLine: ' 14 El Tahrir ',
          city: 'Giza',
          area: '',
        ),
        isTrue,
      );
      expect(
        deliveryMatchesSavedProfile(
          profile: _profile,
          phone: '01012345678',
          addressLine: '14 El Tahrir',
          city: 'Cairo',
          area: '',
        ),
        isFalse,
      );
      expect(
        deliveryMatchesSavedProfile(
          profile: null,
          phone: '01012345678',
          addressLine: '14 El Tahrir',
          city: 'Giza',
          area: '',
        ),
        isFalse,
      );
    });
  });
}
