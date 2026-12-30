import 'package:boson/core/theme/boson_status_colors.dart';
import 'package:boson/core/widgets/boson_dot.dart';
import 'package:boson/core/widgets/boson_dot_label.dart';
import 'package:boson/features/catalog/domain/variant_selection.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// Stock state. Cards use the boolean. Details passes the selected count.
class StockBadge extends StatelessWidget {
  /// Creates a badge for [inStock].
  ///
  /// [stockCount] null keeps the two-state card badge. A count uses
  /// [stockLabelFor]: zero is out of stock, 1 through 5 is low stock, and
  /// 6 or more is in stock.
  const StockBadge({required this.inStock, this.stockCount, super.key});

  /// True when any active variant has stock. Ignored when [stockCount] is set.
  final bool inStock;

  /// Units on the selected variant, when the screen has one.
  final int? stockCount;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final status = BosonStatusColors.of(context);
    final count = stockCount;
    final label = count == null
        ? (inStock ? StockLabel.inStock : StockLabel.outOfStock)
        : stockLabelFor(count);
    final large = count != null;
    return switch (label) {
      StockLabel.outOfStock => BosonDotLabel(
        label: l10n.outOfStock,
        dot: BosonDot(
          size: 8,
          color: scheme.onSurfaceVariant,
          fill: BosonDotFill.none,
        ),
        color: scheme.onSurfaceVariant,
        large: large,
      ),
      StockLabel.lowStock => BosonDotLabel(
        label: l10n.onlyLeft(count!),
        dot: BosonDot(size: 8, color: status.warning, fill: BosonDotFill.half),
        color: status.warning,
        large: large,
      ),
      StockLabel.inStock => BosonDotLabel(
        label: l10n.inStock,
        dot: BosonDot(color: status.success),
        color: scheme.onSurface,
        large: large,
      ),
    };
  }
}
