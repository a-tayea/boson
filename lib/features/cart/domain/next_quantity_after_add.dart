import 'dart:math';

/// Most units one cart line can hold.
///
/// Same cap `set_cart_quantity` enforces. Stock above the current line is
/// still the server's decision.
const int cartQuantityCap = 10;

/// Absolute quantity to send after adding [addQuantity] to a displayed line.
///
/// Returns `min(10, displayedQuantity + addQuantity)`, or null when that
/// value equals [displayedQuantity]. Null means the line is already at the
/// cap and the caller sends nothing. [displayedQuantity] is 0 when the
/// loaded cart has no line for this variant. Stock is not applied here.
///
/// A displayed quantity above 10 is not produced by this function or by the
/// server check. The result is still 10, which is a set rather than a no-op.
///
/// Throws [ArgumentError] when [displayedQuantity] is negative or
/// [addQuantity] is less than 1.
int? nextQuantityAfterAdd({
  required int displayedQuantity,
  required int addQuantity,
}) {
  if (displayedQuantity < 0) {
    throw ArgumentError.value(
      displayedQuantity,
      'displayedQuantity',
      'Displayed quantity must be zero or greater.',
    );
  }
  if (addQuantity < 1) {
    throw ArgumentError.value(
      addQuantity,
      'addQuantity',
      'Add quantity must be at least 1.',
    );
  }
  final next = min(cartQuantityCap, displayedQuantity + addQuantity);
  if (next == displayedQuantity) {
    return null;
  }
  return next;
}
