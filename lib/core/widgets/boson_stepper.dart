import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// Minus, quantity, plus. A null callback disables that side.
class BosonStepper extends StatelessWidget {
  /// Creates a stepper for [productName].
  const BosonStepper({
    required this.productName,
    required this.quantity,
    required this.onDecrease,
    required this.onIncrease,
    super.key,
  });

  /// Named in the semantics label.
  final String productName;

  /// Current quantity.
  final int quantity;

  /// Lowers the quantity.
  final VoidCallback? onDecrease;

  /// Raises the quantity.
  final VoidCallback? onIncrease;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    return Semantics(
      container: true,
      label: l10n.quantityFor(productName),
      child: Material(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(BosonRadii.control),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: l10n.decreaseQuantity,
              onPressed: onDecrease,
              icon: const Icon(Icons.remove, size: 20),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 22),
              child: Text(
                '$quantity',
                textAlign: TextAlign.center,
                style: type.figuresSm.copyWith(
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurface,
                ),
              ),
            ),
            IconButton(
              tooltip: l10n.increaseQuantity,
              onPressed: onIncrease,
              icon: const Icon(Icons.add, size: 20),
            ),
          ],
        ),
      ),
    );
  }
}
