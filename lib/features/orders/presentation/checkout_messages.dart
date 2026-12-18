import 'package:boson/core/error/failure.dart';
import 'package:boson/l10n/app_localizations.dart';

/// User-facing copy for a failed place or a failed total load.
///
/// `CART_EMPTY`, `ADDRESS_REQUIRED`, and `PHONE_REQUIRED` all arrive as
/// [ValidationFailure]. The form is meant to block those calls.
String checkoutFailureText(AppLocalizations l10n, Failure failure) {
  return switch (failure) {
    NetworkFailure() => l10n.orderUncertainBody,
    PriceChangedFailure() => l10n.priceChangedBody,
    StockFailure() => l10n.checkoutStockRejected,
    ValidationFailure() => l10n.checkoutValidationFailed,
    AuthFailure() => l10n.checkoutAuthFailed,
    _ => l10n.checkoutPlaceFailed,
  };
}
