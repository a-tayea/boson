import 'package:boson/core/error/failure.dart';
import 'package:boson/features/cart/domain/entities/cart_line.dart';
import 'package:boson/features/cart/presentation/bloc/cart_state.dart';
import 'package:boson/features/orders/domain/entities/cart_total.dart';
import 'package:boson/features/orders/presentation/bloc/order_state.dart';
import 'package:boson/features/orders/presentation/checkout_session.dart';
import 'package:boson/features/profile/domain/entities/profile.dart';
import 'package:flutter_test/flutter_test.dart';

const _total = CartTotal(subtotal: 40000, shipping: 5000, total: 45000);
final _line = CartLine(
  id: 'line-1',
  createdAt: DateTime.utc(2026),
  variantId: 'a3000000-0000-4000-8000-000000000001',
  productId: 'a2000000-0000-4000-8000-000000000001',
  quantity: 1,
  unitPricePiasters: 10000,
  name: 'Phone',
  color: 'Titanium Gray',
  storageOrSize: '256 GB',
  thumbnailPath: null,
  stock: 8,
  isAvailable: true,
  isShort: false,
);

CartReady _ready({
  bool isGuest = false,
  bool isSyncing = false,
  bool persistFailed = false,
  bool mergeFailed = false,
  bool localClearFailed = false,
  bool needsLocalClear = false,
  bool awaitingReconciliation = false,
}) {
  return CartReady(
    confirmed: [_line],
    displayed: [_line],
    isGuest: isGuest,
    isSyncing: isSyncing,
    persistFailed: persistFailed,
    mergeFailed: mergeFailed,
    localClearFailed: localClearFailed,
    needsLocalClear: needsLocalClear,
    awaitingReconciliation: awaitingReconciliation,
  );
}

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

  group('checkoutCartSettled', () {
    test('accepts a signed-in ready cart, including local-clear failure', () {
      expect(checkoutCartSettled(_ready()), isTrue);
      expect(checkoutCartSettled(_ready(localClearFailed: true)), isTrue);
      expect(checkoutCartSettled(_ready(awaitingReconciliation: true)), isTrue);
    });

    test(
      'rejects loading, guest, sync, merge, persist, and leftover clear',
      () {
        expect(checkoutCartSettled(const CartInitial()), isFalse);
        expect(checkoutCartSettled(const CartLoading()), isFalse);
        expect(
          checkoutCartSettled(const CartLoadFailure(NetworkFailure())),
          isFalse,
        );
        expect(checkoutCartSettled(_ready(isGuest: true)), isFalse);
        expect(checkoutCartSettled(_ready(isSyncing: true)), isFalse);
        expect(checkoutCartSettled(_ready(mergeFailed: true)), isFalse);
        expect(checkoutCartSettled(_ready(persistFailed: true)), isFalse);
        expect(checkoutCartSettled(_ready(needsLocalClear: true)), isFalse);
      },
    );
  });

  group('checkout cart Retry and Place order gates', () {
    test('merge and persist-blocked carts ask Checkout for Retry', () {
      expect(checkoutCartMergeFailed(_ready(mergeFailed: true)), isTrue);
      expect(checkoutCartMergeFailed(_ready()), isFalse);
      expect(
        checkoutCartPersistBlocked(
          _ready(persistFailed: true, isSyncing: true),
        ),
        isTrue,
      );
      expect(checkoutCartPersistBlocked(_ready(persistFailed: true)), isFalse);
    });

    test('Place order stays blocked while the cart is unsettled', () {
      expect(checkoutCartReconciling(_ready()), isFalse);
      expect(
        checkoutCartReconciling(_ready(awaitingReconciliation: true)),
        isTrue,
      );
      expect(
        checkoutCartReconciling(_ready(isSyncing: true, isGuest: true)),
        isTrue,
      );
      expect(checkoutCartReconciling(const CartLoading()), isTrue);
      expect(
        canPlaceNormalOrder(
          cartReady: true,
          cartEmpty: false,
          reconciling: checkoutCartReconciling(_ready(isSyncing: true)),
          lineBlocked: false,
          totalPiasters: 45000,
          fieldsValid: true,
          saving: false,
          placing: false,
        ),
        isFalse,
      );
    });
  });

  group('checkoutCartTotalReload', () {
    test('reloads once after the auth-cart wait settles', () {
      expect(
        checkoutCartTotalReload(
          cartSettled: true,
          awaitingAuthCartSettlement: true,
          reloadTotalAfterCart: false,
        ),
        CheckoutCartTotalReload.postSettlement,
      );
    });

    test('does not reload when the entry was already settled', () {
      expect(
        checkoutCartTotalReload(
          cartSettled: true,
          awaitingAuthCartSettlement: false,
          reloadTotalAfterCart: false,
        ),
        CheckoutCartTotalReload.none,
      );
    });

    test('lets the place-failure path own the reload', () {
      expect(
        checkoutCartTotalReload(
          cartSettled: true,
          awaitingAuthCartSettlement: true,
          reloadTotalAfterCart: true,
        ),
        CheckoutCartTotalReload.placeFailure,
      );
    });

    test('does not reload while the cart is unsettled', () {
      expect(
        checkoutCartTotalReload(
          cartSettled: false,
          awaitingAuthCartSettlement: true,
          reloadTotalAfterCart: true,
        ),
        CheckoutCartTotalReload.none,
      );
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
