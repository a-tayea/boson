import 'package:boson/core/error/failure.dart';
import 'package:boson/features/cart/presentation/bloc/cart_state.dart';
import 'package:boson/l10n/app_localizations.dart';

/// Banner copy and Retry for a ready cart.
///
/// Flags win over the raw [Failure]. A leftover-clear freeze is not a persist
/// failure, and a 50-line refusal is not a quantity rejection.
final class CartBannerSpec {
  /// Creates a banner. [onRetry] is set only when Retry can recover.
  const CartBannerSpec({
    required this.message,
    required this.showRetry,
    this.supporting,
    this.isError = true,
  });

  /// Primary sentence.
  final String message;

  /// Optional second sentence, used for merge failure.
  final String? supporting;

  /// True when the banner should offer Retry.
  final bool showRetry;

  /// False for the syncing and adjustment notices.
  final bool isError;
}

/// Banner for [state], or null when the cart is clean.
///
/// Syncing without a persist failure is a non-error notice. Auth-entry persist
/// failure keeps Retry even while [CartReady.isSyncing] is true, because that
/// Retry is what unblocks merge.
CartBannerSpec? cartBannerSpec(AppLocalizations l10n, CartReady state) {
  if (state.mergeFailed) {
    return CartBannerSpec(
      message: l10n.cartMergeFailed,
      supporting: l10n.cartMergeFailedBody,
      showRetry: true,
    );
  }
  if (state.needsLocalClear) {
    return CartBannerSpec(message: l10n.cartGuestClearFailed, showRetry: true);
  }
  if (state.persistFailed && state.isSyncing) {
    return CartBannerSpec(message: l10n.cartPersistFailed, showRetry: true);
  }
  if (state.isSyncing) {
    return CartBannerSpec(
      message: l10n.cartSyncing,
      showRetry: false,
      isError: false,
    );
  }
  if (state.guestLineCapReached) {
    return CartBannerSpec(message: l10n.cartGuestLineCap, showRetry: false);
  }
  if (state.persistFailed) {
    return CartBannerSpec(message: l10n.cartPersistFailed, showRetry: true);
  }
  if (state.localClearFailed) {
    return CartBannerSpec(message: l10n.cartLocalClearFailed, showRetry: true);
  }
  if (state.itemsWereAdjusted) {
    return CartBannerSpec(
      message: l10n.cartItemsAdjusted,
      showRetry: false,
      isError: false,
    );
  }
  final failure = state.failure;
  if (failure == null) {
    return null;
  }
  return CartBannerSpec(
    message: cartFailureText(
      l10n,
      failure,
      awaitingReconciliation: state.awaitingReconciliation,
    ),
    showRetry: state.awaitingReconciliation,
  );
}

/// Banner copy for a signed-in mutation or a failed refresh.
///
/// A cart waiting to reconcile always says the refresh failed. Otherwise a
/// stock failure and a rejected quantity each have their own sentence, and
/// every other failure shares one. The dropped action is not retried here.
String cartFailureText(
  AppLocalizations l10n,
  Failure failure, {
  required bool awaitingReconciliation,
}) {
  if (awaitingReconciliation) {
    return l10n.cartRefreshFailed;
  }
  if (failure is StockFailure) {
    return l10n.cartStockRejected;
  }
  if (failure is ValidationFailure) {
    return l10n.cartQuantityRejected;
  }
  return l10n.cartChangeNotSaved;
}

/// True when quantity, remove, and checkout must ignore taps.
bool cartEditsBlocked(CartReady state) {
  return state.awaitingReconciliation ||
      state.isSyncing ||
      state.mergeFailed ||
      state.needsLocalClear;
}
