import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_status_colors.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/features/catalog/domain/variant_selection.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// Stock pill. Cards use the boolean. Details passes the selected count.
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
    final Color background;
    final Color foreground;
    final String text;
    switch (label) {
      case StockLabel.outOfStock:
        background = scheme.errorContainer;
        foreground = scheme.onErrorContainer;
        text = l10n.outOfStock;
      case StockLabel.lowStock:
        background = status.warningContainer;
        foreground = status.onWarningContainer;
        text = l10n.onlyLeft(count!);
      case StockLabel.inStock:
        background = status.successContainer;
        foreground = status.onSuccessContainer;
        text = l10n.inStock;
    }
    return Align(
      alignment: AlignmentDirectional.centerStart,
      widthFactor: 1,
      heightFactor: 1,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(BosonRadii.full),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: BosonSpacing.sm,
            vertical: BosonSpacing.xs,
          ),
          child: Text(
            text,
            style: BosonTypeScale.of(context).labelSm
                .copyWith(color: foreground),
          ),
        ),
      ),
    );
  }
}
