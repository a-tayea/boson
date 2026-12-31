import 'dart:math';

import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/core/utils/money.dart';
import 'package:boson/core/widgets/boson_dot.dart';
import 'package:boson/core/widgets/boson_dot_label.dart';
import 'package:boson/core/widgets/boson_stepper.dart';
import 'package:boson/core/widgets/price_text.dart';
import 'package:boson/features/cart/domain/entities/cart_line.dart';
import 'package:boson/features/cart/domain/next_quantity_after_add.dart';
import 'package:boson/features/cart/presentation/bloc/cart_bloc.dart';
import 'package:boson/features/cart/presentation/bloc/cart_event.dart';
import 'package:boson/features/cart/presentation/cart_display.dart';
import 'package:boson/features/catalog/presentation/catalog_image_urls.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_image.dart';
import 'package:boson/features/catalog/presentation/widgets/stock_badge.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

const _thumbnailExtent = 104.0;

/// One cart row.
///
/// Available lines, including short-stock lines, keep the stepper and open
/// the product. Unavailable lines show a label and remove only.
/// [editsEnabled] is false while the cart is waiting to reconcile.
class CartLineTile extends StatelessWidget {
  /// Creates a row for [line].
  const CartLineTile({
    required this.line,
    required this.editsEnabled,
    super.key,
  });

  /// Displayed line. The bloc owns the quantity.
  final CartLine line;

  /// False while quantity and remove must be ignored.
  final bool editsEnabled;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    final available = line.isAvailable;
    final label = cartVariantLabel(line);
    final onOpen = available ? () => _openProduct(context) : null;
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(
        vertical: BosonSpacing.pageMargin,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Thumbnail(line: line, onOpen: onOpen),
          const SizedBox(width: BosonSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _Name(name: line.name, onOpen: onOpen),
                          if (label != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              label,
                              style: type.caption.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                          const SizedBox(height: BosonSpacing.xs),
                          if (available)
                            StockBadge(
                              inStock: line.stock > 0,
                              stockCount: line.stock,
                            )
                          else
                            const _UnavailableLabel(),
                        ],
                      ),
                    ),
                    _RemoveButton(
                      tooltip: l10n.removeCartItem(line.name),
                      enabled: editsEnabled,
                      onPressed: () => _remove(context),
                    ),
                  ],
                ),
                const SizedBox(height: BosonSpacing.sm),
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: BosonSpacing.sm,
                    runSpacing: BosonSpacing.sm,
                    children: [
                      PriceText(
                        formatPiasters(line.unitPricePiasters),
                        style: type.priceSm.copyWith(color: scheme.onSurface),
                      ),
                      if (available)
                        _QuantityStepper(
                          line: line,
                          editsEnabled: editsEnabled,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _openProduct(BuildContext context) {
    context.push('/product/${line.productId}');
  }

  void _remove(BuildContext context) {
    context.read<CartBloc>().add(CartRemoveRequested(line.variantId));
  }
}

class _Thumbnail extends StatelessWidget {
  const _Thumbnail({required this.line, required this.onOpen});

  final CartLine line;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final urls = context.read<CatalogImageUrls>();
    final image = ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(BosonRadii.lg)),
      child: SizedBox.square(
        dimension: _thumbnailExtent,
        child: CatalogImage(url: urls.urlFor(line.thumbnailPath)),
      ),
    );
    final open = onOpen;
    if (open == null) {
      return image;
    }
    return GestureDetector(onTap: open, child: image);
  }
}

class _Name extends StatelessWidget {
  const _Name({required this.name, required this.onOpen});

  final String name;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final style = BosonTypeScale.of(context).titleMd
        .copyWith(color: Theme.of(context).colorScheme.onSurface);
    final text = Text(
      name,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
    final open = onOpen;
    if (open == null) {
      return text;
    }
    return InkWell(onTap: open, child: text);
  }
}

class _UnavailableLabel extends StatelessWidget {
  const _UnavailableLabel();

  @override
  Widget build(BuildContext context) {
    final error = Theme.of(context).colorScheme.error;
    return BosonDotLabel(
      label: AppLocalizations.of(context).unavailable,
      dot: BosonDot(size: 8, color: error, fill: BosonDotFill.none),
      color: error,
      large: true,
    );
  }
}

class _RemoveButton extends StatelessWidget {
  const _RemoveButton({
    required this.tooltip,
    required this.enabled,
    required this.onPressed,
  });

  final String tooltip;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final button = IconButton(
      tooltip: tooltip,
      onPressed: enabled ? onPressed : null,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
      icon: const Icon(Icons.delete_outline, size: 22),
    );
    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      label: tooltip,
      onTap: enabled ? onPressed : null,
      child: ExcludeSemantics(
        child: enabled ? button : Opacity(opacity: 0.4, child: button),
      ),
    );
  }
}

class _QuantityStepper extends StatelessWidget {
  const _QuantityStepper({required this.line, required this.editsEnabled});

  final CartLine line;
  final bool editsEnabled;

  @override
  Widget build(BuildContext context) {
    final canDecrease = editsEnabled && line.quantity > 1;
    final canIncrease =
        editsEnabled && line.quantity < _increaseLimit(line.stock);
    return BosonStepper(
      productName: line.name,
      quantity: line.quantity,
      onDecrease: canDecrease
          ? () => _setQuantity(context, line.quantity - 1)
          : null,
      onIncrease: canIncrease
          ? () => _setQuantity(context, line.quantity + 1)
          : null,
    );
  }

  void _setQuantity(BuildContext context, int quantity) {
    context.read<CartBloc>().add(
      CartQuantitySetRequested(variantId: line.variantId, quantity: quantity),
    );
  }
}

/// Highest quantity the stepper can set.
///
/// Zero or less cannot increase. A positive stock stops at the cart cap.
int _increaseLimit(int stock) {
  if (stock <= 0) {
    return 0;
  }
  return min(stock, cartQuantityCap);
}
