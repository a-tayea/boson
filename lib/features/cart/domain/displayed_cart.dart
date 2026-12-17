import 'package:boson/features/cart/domain/entities/cart_line.dart';
import 'package:boson/features/cart/domain/entities/cart_line_seed.dart';

/// One queued cart write.
///
/// The in-flight write is the same shape and is kept outside the pending
/// list. Coalescing never rewrites it.
sealed class QueuedCartAction {
  const QueuedCartAction();
}

/// An absolute `set_cart_quantity` for one variant.
///
/// [seed] is present when the line may not be in the confirmed cart. A later
/// set that only changes quantity leaves the seed already stored.
final class QueuedSet extends QueuedCartAction {
  /// Creates a set of [variantId] to [quantity].
  const QueuedSet({required this.variantId, required this.quantity, this.seed});

  /// Variant id.
  final String variantId;

  /// Absolute quantity to send.
  final int quantity;

  /// Display fields for a line the snapshot does not contain yet.
  final CartLineSeed? seed;

  @override
  bool operator ==(Object other) {
    return other is QueuedSet &&
        other.variantId == variantId &&
        other.quantity == quantity &&
        other.seed == seed;
  }

  @override
  int get hashCode => Object.hash(variantId, quantity, seed);
}

/// A `remove_cart_item` for one variant.
final class QueuedRemove extends QueuedCartAction {
  /// Creates a remove of [variantId].
  const QueuedRemove(this.variantId);

  /// Variant id.
  final String variantId;

  @override
  bool operator ==(Object other) {
    return other is QueuedRemove && other.variantId == variantId;
  }

  @override
  int get hashCode => Object.hash(runtimeType, variantId);
}

/// Inserts [action] into [pending].
///
/// [inFlight] is not rewritten. [variantInConfirmed] is true when [action]'s
/// variant is in the last successful snapshot. Pending sets for one variant
/// collapse to the latest quantity and keep the earlier position. A set that
/// arrives after a pending remove stays behind that remove. A remove drops
/// pending sets for that variant. A second remove does not add another. A
/// remove is appended only when the server has the line or the in-flight
/// action is a set that would create it.
List<QueuedCartAction> enqueueCartAction({
  required List<QueuedCartAction> pending,
  required QueuedCartAction? inFlight,
  required bool variantInConfirmed,
  required QueuedCartAction action,
}) {
  return switch (action) {
    QueuedSet() => _enqueueSet(pending, action),
    QueuedRemove() => _enqueueRemove(
      pending,
      inFlight: inFlight,
      variantInConfirmed: variantInConfirmed,
      action: action,
    ),
  };
}

/// Confirmed lines with [actions] applied, in order.
///
/// [actions] is the in-flight write, then the pending queue. An existing
/// line keeps its identity and display fields. Quantity and [CartLine.isShort]
/// change. A missing line is appended from the set's seed. Its id is empty
/// and its timestamp is `DateTime.utc(0)`, because the server has not
/// assigned them yet.
/// A remove drops that variant. Confirmed order is preserved.
List<CartLine> projectDisplayedCart({
  required List<CartLine> confirmed,
  required List<QueuedCartAction> actions,
}) {
  final lines = [...confirmed];
  for (final action in actions) {
    switch (action) {
      case QueuedSet(:final variantId, :final quantity, :final seed):
        final index = lines.indexWhere((line) => line.variantId == variantId);
        if (index >= 0) {
          lines[index] = _withQuantity(lines[index], quantity);
        } else {
          if (seed == null) {
            throw ArgumentError.value(
              variantId,
              'variantId',
              'A queued set for a line the cart does not contain needs a seed.',
            );
          }
          lines.add(_pendingLine(variantId, quantity, seed));
        }
      case QueuedRemove(:final variantId):
        lines.removeWhere((line) => line.variantId == variantId);
    }
  }
  return lines;
}

List<QueuedCartAction> _enqueueSet(
  List<QueuedCartAction> pending,
  QueuedSet action,
) {
  final start = _lastRemoveIndex(pending, action.variantId) + 1;
  final next = <QueuedCartAction>[];
  var collapsed = false;
  for (var index = 0; index < pending.length; index++) {
    final item = pending[index];
    final isTarget =
        index >= start &&
        item is QueuedSet &&
        item.variantId == action.variantId;
    if (!isTarget) {
      next.add(item);
      continue;
    }
    if (!collapsed) {
      next.add(
        QueuedSet(
          variantId: action.variantId,
          quantity: action.quantity,
          seed: action.seed ?? item.seed,
        ),
      );
      collapsed = true;
    }
  }
  if (!collapsed) {
    next.add(action);
  }
  return next;
}

List<QueuedCartAction> _enqueueRemove(
  List<QueuedCartAction> pending, {
  required QueuedCartAction? inFlight,
  required bool variantInConfirmed,
  required QueuedRemove action,
}) {
  final next = <QueuedCartAction>[];
  var keptRemove = false;
  for (final item in pending) {
    if (item is QueuedSet && item.variantId == action.variantId) {
      continue;
    }
    if (item is QueuedRemove && item.variantId == action.variantId) {
      if (!keptRemove) {
        next.add(item);
        keptRemove = true;
      }
      continue;
    }
    next.add(item);
  }
  if (keptRemove) {
    return next;
  }
  if (inFlight is QueuedRemove && inFlight.variantId == action.variantId) {
    return next;
  }
  final inFlightCreatesLine =
      inFlight is QueuedSet && inFlight.variantId == action.variantId;
  if (variantInConfirmed || inFlightCreatesLine) {
    next.add(QueuedRemove(action.variantId));
  }
  return next;
}

int _lastRemoveIndex(List<QueuedCartAction> pending, String variantId) {
  for (var index = pending.length - 1; index >= 0; index--) {
    final action = pending[index];
    if (action is QueuedRemove && action.variantId == variantId) {
      return index;
    }
  }
  return -1;
}

CartLine _withQuantity(CartLine line, int quantity) {
  return CartLine(
    id: line.id,
    createdAt: line.createdAt,
    variantId: line.variantId,
    productId: line.productId,
    quantity: quantity,
    unitPricePiasters: line.unitPricePiasters,
    name: line.name,
    color: line.color,
    storageOrSize: line.storageOrSize,
    thumbnailPath: line.thumbnailPath,
    stock: line.stock,
    isAvailable: line.isAvailable,
    isShort: line.stock < quantity,
  );
}

/// A line that exists only because a queued add has not been confirmed.
///
/// [CartLine.id] is empty. The cart screen keys rows by variant id.
CartLine _pendingLine(String variantId, int quantity, CartLineSeed seed) {
  return CartLine(
    id: '',
    createdAt: DateTime.utc(0),
    variantId: variantId,
    productId: seed.productId,
    quantity: quantity,
    unitPricePiasters: seed.unitPricePiasters,
    name: seed.name,
    color: seed.color,
    storageOrSize: seed.storageOrSize,
    thumbnailPath: seed.thumbnailPath,
    stock: seed.stock,
    isAvailable: true,
    isShort: seed.stock < quantity,
  );
}
