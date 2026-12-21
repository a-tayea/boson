import 'package:boson/features/cart/domain/entities/cart_line.dart';

/// Why `merge_guest_cart` dropped a guest line.
enum GuestCartMergeRemovalReason {
  /// The variant or its product is inactive, or the variant is missing.
  unavailable,

  /// The variant is active and has zero stock.
  outOfStock,
}

/// One guest quantity that the server lowered.
final class GuestCartMergeAdjustment {
  /// Creates an adjustment row.
  const GuestCartMergeAdjustment({
    required this.variantId,
    required this.requested,
    required this.applied,
  });

  /// Variant id.
  final String variantId;

  /// Quantity the guest cart asked to merge.
  final int requested;

  /// Quantity the server stored.
  final int applied;

  @override
  bool operator ==(Object other) {
    return other is GuestCartMergeAdjustment &&
        other.variantId == variantId &&
        other.requested == requested &&
        other.applied == applied;
  }

  @override
  int get hashCode => Object.hash(variantId, requested, applied);
}

/// One guest line that the server did not merge.
final class GuestCartMergeRemoval {
  /// Creates a removal row.
  const GuestCartMergeRemoval({required this.variantId, required this.reason});

  /// Variant id.
  final String variantId;

  /// Why the line was dropped.
  final GuestCartMergeRemovalReason reason;

  @override
  bool operator ==(Object other) {
    return other is GuestCartMergeRemoval &&
        other.variantId == variantId &&
        other.reason == reason;
  }

  @override
  int get hashCode => Object.hash(variantId, reason);
}

/// The `merge_guest_cart` payload: the remote cart plus adjustment rows.
///
/// [adjusted] and [removed] may be empty. A non-empty list is what later
/// UI uses for the adjustment message.
final class GuestCartMergeResult {
  /// Creates a merge result.
  const GuestCartMergeResult({
    required this.cart,
    required this.adjusted,
    required this.removed,
  });

  /// The signed-in cart after the merge, in `get_cart` order.
  final List<CartLine> cart;

  /// Lines whose stored quantity is below the guest quantity.
  final List<GuestCartMergeAdjustment> adjusted;

  /// Guest lines the server did not keep.
  final List<GuestCartMergeRemoval> removed;

  @override
  bool operator ==(Object other) {
    return other is GuestCartMergeResult &&
        _listEquals(other.cart, cart) &&
        _listEquals(other.adjusted, adjusted) &&
        _listEquals(other.removed, removed);
  }

  @override
  int get hashCode => Object.hash(
    Object.hashAll(cart),
    Object.hashAll(adjusted),
    Object.hashAll(removed),
  );
}

bool _listEquals<T>(List<T> left, List<T> right) {
  if (identical(left, right)) {
    return true;
  }
  if (left.length != right.length) {
    return false;
  }
  for (var i = 0; i < left.length; i++) {
    if (left[i] != right[i]) {
      return false;
    }
  }
  return true;
}
