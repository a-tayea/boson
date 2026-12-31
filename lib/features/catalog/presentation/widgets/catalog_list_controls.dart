import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/core/widgets/boson_dot.dart';
import 'package:boson/features/catalog/domain/catalog_filters.dart';
import 'package:boson/features/catalog/domain/product_list_sort.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// How many applied filters the Filters button should announce.
///
/// Price counts once, whether one bound or both are set. [countCategory]
/// is true on Search, where the sheet owns the category. Minimum rating
/// counts once when it is set.
int catalogFilterCount(CatalogFilters filters, {required bool countCategory}) {
  var count = 0;
  if (countCategory && filters.categoryId != null) {
    count++;
  }
  if (filters.minPricePiasters != null || filters.maxPricePiasters != null) {
    count++;
  }
  if (filters.inStockOnly) {
    count++;
  }
  if (filters.minRating != null) {
    count++;
  }
  return count;
}

/// Sort menu. The current order is the label.
class CatalogSortMenu extends StatelessWidget {
  /// Creates a menu for [sort].
  const CatalogSortMenu({
    required this.sort,
    required this.onChanged,
    super.key,
  });

  /// Applied order.
  final ProductListSort sort;

  /// Called when the user picks a different order.
  final ValueChanged<ProductListSort> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopupMenuButton<ProductListSort>(
      tooltip: l10n.sortBy,
      initialValue: sort,
      position: PopupMenuPosition.under,
      borderRadius: BorderRadius.circular(BosonRadii.md),
      onSelected: (value) {
        if (value != sort) {
          onChanged(value);
        }
      },
      itemBuilder: (context) {
        return [
          for (final value in const [
            ProductListSort.newest,
            ProductListSort.priceAscending,
            ProductListSort.priceDescending,
            ProductListSort.rating,
          ])
            PopupMenuItem(
              value: value,
              child: _SortOption(
                label: _sortLabel(l10n, value),
                selected: value == sort,
              ),
            ),
        ];
      },
      child: _BarPill(icon: Icons.swap_vert, label: _sortLabel(l10n, sort)),
    );
  }
}

class _SortOption extends StatelessWidget {
  const _SortOption({required this.label, required this.selected});

  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final type = BosonTypeScale.of(context);
    return Row(
      children: [
        SizedBox(
          width: BosonSpacing.sm,
          child: selected ? const BosonDot(size: 8) : null,
        ),
        const SizedBox(width: BosonSpacing.md),
        Flexible(
          child: Text(
            label,
            style: type.bodyMd.copyWith(
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
      ],
    );
  }
}

/// Opens the filter sheet. [count] is the applied-filter badge.
class CatalogFiltersButton extends StatelessWidget {
  /// Creates the Filters button.
  const CatalogFiltersButton({
    required this.count,
    required this.onPressed,
    super.key,
  });

  /// Applied filters. Zero hides the badge.
  final int count;

  /// Opens the sheet.
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    final label = count == 0 ? l10n.filters : l10n.appliedFilters(count);
    return Semantics(
      button: true,
      label: label,
      child: ExcludeSemantics(
        child: _BarPill(
          icon: Icons.tune,
          label: l10n.filters,
          onPressed: onPressed,
          trailing: count == 0
              ? null
              : DecoratedBox(
                  decoration: BoxDecoration(
                    color: scheme.secondary,
                    shape: BoxShape.circle,
                  ),
                  child: SizedBox.square(
                    dimension: 20,
                    child: Center(
                      child: Text(
                        '$count',
                        style: type.labelSm.copyWith(
                          fontWeight: FontWeight.w600,
                          color: scheme.onSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

class _BarPill extends StatelessWidget {
  const _BarPill({
    required this.icon,
    required this.label,
    this.onPressed,
    this.trailing,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    final trailing = this.trailing;
    return Material(
      color: scheme.surfaceContainer,
      borderRadius: BorderRadius.circular(BosonRadii.md),
      child: InkWell(
        borderRadius: BorderRadius.circular(BosonRadii.md),
        onTap: onPressed,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: BosonSpacing.touchTarget,
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.only(
              start: BosonSpacing.md,
              end: 14,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 20, color: scheme.onSurface),
                const SizedBox(width: BosonSpacing.sm),
                Text(
                  label,
                  style: type.labelMd.copyWith(color: scheme.onSurface),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: BosonSpacing.sm),
                  trailing,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _sortLabel(AppLocalizations l10n, ProductListSort sort) {
  return switch (sort) {
    ProductListSort.newest => l10n.sortNewest,
    ProductListSort.priceAscending => l10n.sortPriceLowToHigh,
    ProductListSort.priceDescending => l10n.sortPriceHighToLow,
    ProductListSort.rating => l10n.sortRating,
  };
}
