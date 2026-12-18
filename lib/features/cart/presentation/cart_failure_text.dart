import 'package:boson/core/error/failure.dart';
import 'package:boson/l10n/app_localizations.dart';

/// Banner copy for a ready cart.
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
