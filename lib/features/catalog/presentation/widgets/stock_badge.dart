import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_status_colors.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// "In stock" or "Out of stock". Low-stock copy arrives with variants.
class StockBadge extends StatelessWidget {
  /// Creates a badge for [inStock].
  const StockBadge({required this.inStock, super.key});

  /// True when any active variant has stock.
  final bool inStock;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final status = BosonStatusColors.of(context);
    final background = inStock
        ? status.successContainer
        : scheme.errorContainer;
    final foreground = inStock
        ? status.onSuccessContainer
        : scheme.onErrorContainer;
    return Align(
      alignment: AlignmentDirectional.centerStart,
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
            inStock ? l10n.inStock : l10n.outOfStock,
            style: BosonTypeScale.of(context).labelSm
                .copyWith(color: foreground),
          ),
        ),
      ),
    );
  }
}
