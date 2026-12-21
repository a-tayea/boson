import 'package:boson/features/cart/data/models/guest_cart_rows.dart';
import 'package:boson/features/cart/domain/entities/guest_cart_merge_result.dart';

/// Reads one `adjusted` row from `merge_guest_cart`.
///
/// Throws [FormatException] when a field has the wrong shape. The message
/// is the field name, not the row.
GuestCartMergeAdjustment parseGuestCartMergeAdjustment(
  Map<String, dynamic> row,
) {
  return GuestCartMergeAdjustment(
    variantId: _requiredId(row, 'variant_id'),
    requested: _positiveInt(row, 'requested'),
    applied: _positiveInt(row, 'applied'),
  );
}

/// Reads one `removed` row from `merge_guest_cart`.
///
/// Throws [FormatException] when a field has the wrong shape, including an
/// unknown [GuestCartMergeRemoval.reason].
GuestCartMergeRemoval parseGuestCartMergeRemoval(Map<String, dynamic> row) {
  return GuestCartMergeRemoval(
    variantId: _requiredId(row, 'variant_id'),
    reason: _reason(row),
  );
}

String _requiredId(Map<String, dynamic> row, String field) {
  final value = row[field];
  if (value is! String || !isGuestCartVariantId(value)) {
    throw FormatException(field);
  }
  return value;
}

int _positiveInt(Map<String, dynamic> row, String field) {
  final value = row[field];
  if (value is! int || value <= 0) {
    throw FormatException(field);
  }
  return value;
}

GuestCartMergeRemovalReason _reason(Map<String, dynamic> row) {
  final value = row['reason'];
  return switch (value) {
    'unavailable' => GuestCartMergeRemovalReason.unavailable,
    'out_of_stock' => GuestCartMergeRemovalReason.outOfStock,
    _ => throw const FormatException('reason'),
  };
}
