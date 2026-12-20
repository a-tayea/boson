import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/core/utils/money.dart';
import 'package:boson/features/catalog/domain/catalog_filters.dart';
import 'package:boson/features/catalog/domain/entities/category.dart';
import 'package:boson/features/catalog/domain/repositories/catalog_repository.dart';
import 'package:boson/features/catalog/domain/use_cases/catalog_use_cases.dart';
import 'package:boson/features/catalog/presentation/price_span.dart';
import 'package:boson/features/catalog/presentation/price_span_cubit.dart';
import 'package:boson/features/catalog/presentation/price_span_state.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Opens the filter sheet.
///
/// [includeCategory] is true on Search. A category route passes
/// [lockedCategoryId] so the span matches that route and the sheet does
/// not offer a second category picker. The draft, including minimum
/// rating, is applied only from the buttons. Dragging the slider does
/// not call [onApply].
Future<void> showCatalogFilterSheet({
  required BuildContext context,
  required CatalogFilters applied,
  required List<Category> categories,
  required bool includeCategory,
  required String searchText,
  required String? lockedCategoryId,
  required ValueChanged<CatalogFilters> onApply,
  required VoidCallback onClear,
}) {
  final getProducts = GetProducts(context.read<CatalogRepository>());
  final initialCategoryId = includeCategory
      ? applied.categoryId
      : lockedCategoryId;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) {
      return BlocProvider(
        create: (_) => PriceSpanCubit(
          getProducts,
          searchText,
          categoryId: initialCategoryId,
        ),
        child: _CatalogFilterSheet(
          applied: applied,
          categories: categories,
          includeCategory: includeCategory,
          onApply: onApply,
          onClear: onClear,
        ),
      );
    },
  );
}

class _CatalogFilterSheet extends StatefulWidget {
  const _CatalogFilterSheet({
    required this.applied,
    required this.categories,
    required this.includeCategory,
    required this.onApply,
    required this.onClear,
  });

  final CatalogFilters applied;
  final List<Category> categories;
  final bool includeCategory;
  final ValueChanged<CatalogFilters> onApply;
  final VoidCallback onClear;

  @override
  State<_CatalogFilterSheet> createState() => _CatalogFilterSheetState();
}

class _CatalogFilterSheetState extends State<_CatalogFilterSheet> {
  late String? _draftCategoryId = widget.includeCategory
      ? widget.applied.categoryId
      : null;
  late bool _inStockOnly = widget.applied.inStockOnly;
  late int? _draftMinRating = widget.applied.minRating;
  int? _minPounds;
  int? _maxPounds;

  /// Zero is the span that opened with the sheet. A category change
  /// increments it so the thumbs move to the new full span.
  var _spanToken = 0;
  var _alignedToken = -1;

  void _selectCategory(String? id) {
    if (id == _draftCategoryId) {
      return;
    }
    setState(() {
      _draftCategoryId = id;
      _spanToken++;
      _minPounds = null;
      _maxPounds = null;
    });
    context.read<PriceSpanCubit>().load(categoryId: id);
  }

  void _selectMinRating(int rating) {
    setState(() {
      _draftMinRating = _draftMinRating == rating ? null : rating;
    });
  }

  void _onSpan(PriceSpanState state) {
    if (state is! PriceSpanReady || _alignedToken == _spanToken) {
      return;
    }
    final span = state.span;
    setState(() {
      _alignedToken = _spanToken;
      if (_spanToken == 0) {
        _alignToApplied(span);
      } else {
        _minPounds = span.minPounds;
        _maxPounds = span.maxPounds;
      }
    });
  }

  void _alignToApplied(PriceSpan span) {
    final minimum = widget.applied.minPricePiasters;
    final maximum = widget.applied.maxPricePiasters;
    if (minimum == null || maximum == null || !span.canSlide) {
      _minPounds = span.minPounds;
      _maxPounds = span.maxPounds;
      return;
    }
    var low = (minimum ~/ 100).clamp(span.minPounds, span.maxPounds);
    var high = ((maximum + 99) ~/ 100).clamp(span.minPounds, span.maxPounds);
    if (low > high) {
      low = span.minPounds;
      high = span.maxPounds;
    }
    _minPounds = low;
    _maxPounds = high;
  }

  CatalogFilters _draft(PriceSpanState spanState) {
    final bounds = _priceBounds(spanState);
    return CatalogFilters(
      categoryId: widget.includeCategory ? _draftCategoryId : null,
      minPricePiasters: bounds.minPricePiasters,
      maxPricePiasters: bounds.maxPricePiasters,
      inStockOnly: _inStockOnly,
      minRating: _draftMinRating,
    );
  }

  ({int? minPricePiasters, int? maxPricePiasters}) _priceBounds(
    PriceSpanState spanState,
  ) {
    final minimum = _minPounds;
    final maximum = _maxPounds;
    return switch (spanState) {
      PriceSpanReady(:final span) when minimum != null && maximum != null =>
        appliedPriceBounds(span: span, minPounds: minimum, maxPounds: maximum),
      PriceSpanEmpty() => (minPricePiasters: null, maxPricePiasters: null),
      PriceSpanLoading() || PriceSpanFailure() when _spanToken == 0 => (
        minPricePiasters: widget.applied.minPricePiasters,
        maxPricePiasters: widget.applied.maxPricePiasters,
      ),
      _ => (minPricePiasters: null, maxPricePiasters: null),
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: BlocConsumer<PriceSpanCubit, PriceSpanState>(
        listener: (context, state) => _onSpan(state),
        builder: (context, spanState) {
          return ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.9,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    BosonSpacing.xl,
                    BosonSpacing.sm,
                    BosonSpacing.sm,
                    BosonSpacing.md,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.filters,
                          style: type.headlineSm.copyWith(
                            color: scheme.onSurface,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: l10n.closeFilters,
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: BosonSpacing.xl,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (widget.includeCategory) ...[
                          Text(
                            l10n.category,
                            style: type.labelMd.copyWith(
                              color: scheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: BosonSpacing.sm),
                          _CategoryChoices(
                            categories: widget.categories,
                            selectedId: _draftCategoryId,
                            onSelected: _selectCategory,
                          ),
                          const SizedBox(height: BosonSpacing.lg),
                        ],
                        _PriceSection(
                          spanState: spanState,
                          minPounds: _minPounds,
                          maxPounds: _maxPounds,
                          onChanged: (minimum, maximum) {
                            setState(() {
                              _minPounds = minimum;
                              _maxPounds = maximum;
                            });
                          },
                        ),
                        const SizedBox(height: BosonSpacing.lg),
                        Text(
                          l10n.availability,
                          style: type.labelMd.copyWith(color: scheme.onSurface),
                        ),
                        const SizedBox(height: BosonSpacing.sm),
                        SizedBox(
                          width: double.infinity,
                          child: _StockToggle(
                            selected: _inStockOnly,
                            onPressed: () {
                              setState(() => _inStockOnly = !_inStockOnly);
                            },
                          ),
                        ),
                        const SizedBox(height: BosonSpacing.lg),
                        Text(
                          l10n.minimumRating,
                          style: type.labelMd.copyWith(color: scheme.onSurface),
                        ),
                        const SizedBox(height: BosonSpacing.sm),
                        _RatingChoices(
                          selected: _draftMinRating,
                          onSelected: _selectMinRating,
                        ),
                        const SizedBox(height: BosonSpacing.xs),
                        Text(
                          l10n.excludesUnratedProducts,
                          style: type.caption.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: BosonSpacing.lg),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    BosonSpacing.xl,
                    BosonSpacing.sm,
                    BosonSpacing.xl,
                    BosonSpacing.lg,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            final clear =
                                widget.applied != CatalogFilters.empty;
                            Navigator.of(context).pop();
                            if (clear) {
                              widget.onClear();
                            }
                          },
                          child: Text(l10n.clearFilters),
                        ),
                      ),
                      const SizedBox(width: BosonSpacing.md),
                      Expanded(
                        child: FilledButton(
                          onPressed: () {
                            final filters = _draft(spanState);
                            final changed = filters != widget.applied;
                            Navigator.of(context).pop();
                            if (changed) {
                              widget.onApply(filters);
                            }
                          },
                          child: Text(l10n.apply),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _CategoryChoices extends StatelessWidget {
  const _CategoryChoices({
    required this.categories,
    required this.selectedId,
    required this.onSelected,
  });

  final List<Category> categories;
  final String? selectedId;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: BosonSpacing.sm,
      runSpacing: BosonSpacing.sm,
      children: [
        for (final category in categories)
          _ChoicePill(
            label: category.name,
            selected: category.id == selectedId,
            onPressed: () {
              onSelected(category.id == selectedId ? null : category.id);
            },
          ),
      ],
    );
  }
}

class _RatingChoices extends StatelessWidget {
  const _RatingChoices({required this.selected, required this.onSelected});

  final int? selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        Expanded(
          child: _RatingPill(
            label: l10n.rating3Plus,
            selected: selected == 3,
            onPressed: () => onSelected(3),
          ),
        ),
        const SizedBox(width: BosonSpacing.sm),
        Expanded(
          child: _RatingPill(
            label: l10n.rating4Plus,
            selected: selected == 4,
            onPressed: () => onSelected(4),
          ),
        ),
      ],
    );
  }
}

class _RatingPill extends StatelessWidget {
  const _RatingPill({
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    final foreground = selected
        ? scheme.onSecondaryContainer
        : scheme.onSurface;
    return Material(
      color: selected ? scheme.secondaryContainer : scheme.surface,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected ? scheme.secondary : scheme.outlineVariant,
        ),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onPressed,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: BosonSpacing.touchTarget,
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: BosonSpacing.lg,
            ),
            child: Center(
              child: Text(
                label,
                style: type.labelMd.copyWith(color: foreground),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PriceSection extends StatelessWidget {
  const _PriceSection({
    required this.spanState,
    required this.minPounds,
    required this.maxPounds,
    required this.onChanged,
  });

  final PriceSpanState spanState;
  final int? minPounds;
  final int? maxPounds;
  final void Function(int minimum, int maximum) onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    final current = spanState;
    final span = current is PriceSpanReady ? current.span : null;
    final minimum = minPounds;
    final maximum = maxPounds;
    final label = span == null || minimum == null || maximum == null
        ? null
        : l10n.priceSpanLabel(
            formatPiasters(minimum * 100),
            formatPiasters(maximum * 100),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.priceRange,
                style: type.labelMd.copyWith(color: scheme.onSurface),
              ),
            ),
            if (label != null)
              Text(label, style: type.monoSm.copyWith(color: scheme.primary)),
          ],
        ),
        const SizedBox(height: BosonSpacing.sm),
        switch (spanState) {
          PriceSpanLoading() => const SizedBox(
            height: BosonSpacing.touchTarget,
            child: Center(child: CircularProgressIndicator()),
          ),
          PriceSpanFailure() => _SpanFailure(
            onRetry: () => context.read<PriceSpanCubit>().retry(),
          ),
          PriceSpanEmpty() => const SizedBox.shrink(),
          PriceSpanReady(:final span) when !span.canSlide => Text(
            formatPiasters(span.minPounds * 100),
            style: type.monoSm.copyWith(color: scheme.primary),
          ),
          PriceSpanReady(:final span) when minimum != null && maximum != null =>
            RangeSlider(
              min: span.minPounds.toDouble(),
              max: span.maxPounds.toDouble(),
              values: RangeValues(minimum.toDouble(), maximum.toDouble()),
              labels: RangeLabels('$minimum', '$maximum'),
              onChanged: (values) {
                final low = values.start.round().clamp(
                  span.minPounds,
                  span.maxPounds,
                );
                final high = values.end.round().clamp(
                  span.minPounds,
                  span.maxPounds,
                );
                onChanged(low, high);
              },
            ),
          PriceSpanReady() => const SizedBox(
            height: BosonSpacing.touchTarget,
            child: Center(child: CircularProgressIndicator()),
          ),
        },
      ],
    );
  }
}

class _SpanFailure extends StatelessWidget {
  const _SpanFailure({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final type = BosonTypeScale.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.priceRangeUnavailable,
          style: type.bodySm.copyWith(color: scheme.onSurfaceVariant),
        ),
        TextButton(onPressed: onRetry, child: Text(l10n.retry)),
      ],
    );
  }
}

class _StockToggle extends StatelessWidget {
  const _StockToggle({required this.selected, required this.onPressed});

  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    final foreground = selected
        ? scheme.onSecondaryContainer
        : scheme.onSurface;
    return Material(
      color: selected ? scheme.secondaryContainer : scheme.surface,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected ? scheme.secondary : scheme.outlineVariant,
        ),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onPressed,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: BosonSpacing.touchTarget,
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: BosonSpacing.lg,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (selected) ...[
                  Icon(Icons.check, size: 16, color: foreground),
                  const SizedBox(width: BosonSpacing.xs),
                ],
                Text(
                  l10n.inStockOnly,
                  style: type.labelMd.copyWith(color: foreground),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ChoicePill extends StatelessWidget {
  const _ChoicePill({
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    final foreground = selected ? scheme.onPrimary : scheme.onSurface;
    return Material(
      color: selected ? scheme.primary : scheme.surface,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected ? scheme.primary : scheme.outlineVariant,
        ),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onPressed,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: BosonSpacing.touchTarget,
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: BosonSpacing.lg,
            ),
            child: Center(
              child: Text(
                label,
                style: type.labelMd.copyWith(color: foreground),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
