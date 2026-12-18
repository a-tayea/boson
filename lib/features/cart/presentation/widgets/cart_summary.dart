import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/core/utils/money.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Estimated subtotal and the button that opens checkout.
///
/// Shown only when the cart has lines. [checkoutEnabled] is false while the
/// cart is waiting to reconcile. The button navigates and does not place an
/// order.
class CartSummary extends StatelessWidget {
  /// Creates the summary for [subtotalPiasters].
  const CartSummary({
    required this.subtotalPiasters,
    required this.checkoutEnabled,
    super.key,
  });

  /// Sum of displayed line totals, in piasters.
  final int subtotalPiasters;

  /// False while checkout must not open on a cart that may not match the server.
  final bool checkoutEnabled;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsetsDirectional.all(BosonSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: Text(
                    l10n.estimatedSubtotal,
                    style: type.titleSm.copyWith(color: scheme.onSurface),
                  ),
                ),
                const SizedBox(width: BosonSpacing.md),
                Text(
                  formatPiasters(subtotalPiasters),
                  style: type.priceLg.copyWith(color: scheme.onSurface),
                ),
              ],
            ),
            const SizedBox(height: BosonSpacing.md),
            Text(
              l10n.subtotalDisclaimer,
              style: type.bodySm.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: BosonSpacing.md),
            FilledButton(
              style: ButtonStyle(
                minimumSize: const WidgetStatePropertyAll(
                  Size(double.infinity, BosonSpacing.touchTarget),
                ),
                backgroundColor: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.disabled)) {
                    return scheme.onSurface.withValues(alpha: 0.12);
                  }
                  return scheme.primary;
                }),
                foregroundColor: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.disabled)) {
                    return scheme.onSurface.withValues(alpha: 0.38);
                  }
                  return scheme.onPrimary;
                }),
              ),
              onPressed: checkoutEnabled
                  ? () => context.push('/checkout')
                  : null,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(l10n.proceedToCheckout),
                    const SizedBox(width: BosonSpacing.sm),
                    const Icon(Icons.arrow_forward, size: 20),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
