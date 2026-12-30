import 'package:boson/core/theme/boson_colors.dart';
import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/core/utils/money.dart';
import 'package:boson/core/widgets/price_text.dart';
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
    final largeText = MediaQuery.textScalerOf(context).scale(10) > 13;
    final label = Text(
      l10n.estimatedSubtotal,
      style: type.bodyMd.copyWith(color: scheme.onPrimary),
    );
    final subtotal = PriceText(
      formatPiasters(subtotalPiasters),
      minorColor: BosonColors.onInkVariant,
      style: type.priceLg.copyWith(
        fontWeight: FontWeight.w400,
        color: scheme.onPrimary,
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.primary,
        borderRadius: BorderRadius.circular(BosonRadii.panel),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(20, 22, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (largeText) ...[
              label,
              subtotal,
            ] else
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Expanded(child: label),
                  const SizedBox(width: BosonSpacing.md),
                  subtotal,
                ],
              ),
            const SizedBox(height: BosonSpacing.sm),
            Text(
              l10n.subtotalDisclaimer,
              style: type.caption.copyWith(color: BosonColors.onInkVariant),
            ),
            const SizedBox(height: 18),
            FilledButton(
              style: ButtonStyle(
                backgroundColor: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.disabled)) {
                    return scheme.onPrimary.withValues(alpha: 0.1);
                  }
                  return scheme.onPrimary;
                }),
                foregroundColor: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.disabled)) {
                    return BosonColors.disabledOnInk;
                  }
                  return scheme.primary;
                }),
                overlayColor: WidgetStatePropertyAll(
                  scheme.primary.withValues(alpha: 0.08),
                ),
              ),
              onPressed: checkoutEnabled ? () => context.go('/checkout') : null,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(l10n.proceedToCheckout),
                    const SizedBox(width: 10),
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
