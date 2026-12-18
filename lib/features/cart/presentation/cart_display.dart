import 'package:boson/features/cart/domain/entities/cart_line.dart';
import 'package:boson/features/cart/presentation/bloc/cart_state.dart';

/// Sum of displayed quantities.
///
/// Zero before a ready cart, and zero for an empty one. The header and the
/// shell badge both use this so they cannot drift.
int displayedQuantityTotal(CartState state) {
  if (state is! CartReady) {
    return 0;
  }
  var total = 0;
  for (final line in state.displayed) {
    total += line.quantity;
  }
  return total;
}

/// Estimated subtotal in piasters for every displayed line.
///
/// Unavailable and short lines are included. This is not the payable total.
int estimatedSubtotalPiasters(List<CartLine> lines) {
  var total = 0;
  for (final line in lines) {
    total += line.unitPricePiasters * line.quantity;
  }
  return total;
}

/// Color and storage joined for a cart row, or null when both are absent.
String? cartVariantLabel(CartLine line) {
  final parts = <String>[];
  final color = line.color;
  final storage = line.storageOrSize;
  if (color != null && color.isNotEmpty) {
    parts.add(color);
  }
  if (storage != null && storage.isNotEmpty) {
    parts.add(storage);
  }
  if (parts.isEmpty) {
    return null;
  }
  return parts.join(' · ');
}
