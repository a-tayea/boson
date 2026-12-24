import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/core/utils/money.dart';
import 'package:boson/features/catalog/domain/entities/product_variant.dart';
import 'package:boson/features/catalog/domain/variant_selection.dart';
import 'package:boson/features/catalog/presentation/product_details_cubit.dart';
import 'package:boson/features/catalog/presentation/product_details_state.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_feedback.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_skeleton.dart';
import 'package:boson/features/catalog/presentation/widgets/product_image_carousel.dart';
import 'package:boson/features/catalog/presentation/widgets/rating_label.dart';
import 'package:boson/features/catalog/presentation/widgets/stock_badge.dart';
import 'package:boson/features/wishlist/presentation/widgets/wishlist_button.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

/// Product details. Add reports the selection and does not write a cart.
class ProductDetailsPage extends StatelessWidget {
  /// Creates the details screen. The cubit is owned by the route.
  ///
  /// [onAddToCart] runs for an in-stock selection. The product route supplies it.
  const ProductDetailsPage({this.onAddToCart, super.key});

  /// Called with the resolved variant id and the stepper quantity.
  final void Function(String variantId, int quantity)? onAddToCart;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const _DetailsHeader(),
            Expanded(
              child: BlocBuilder<ProductDetailsCubit, ProductDetailsState>(
                builder: (context, state) {
                  return switch (state) {
                    ProductDetailsLoading() => const SingleChildScrollView(
                      child: ProductDetailsSkeleton(),
                    ),
                    ProductDetailsNotFound() => CatalogFeedback(
                      title: AppLocalizations.of(context).productNotFound,
                      icon: Icons.search_off,
                    ),
                    ProductDetailsFailure() => CatalogFeedback(
                      title: AppLocalizations.of(context).productLoadFailed,
                      icon: Icons.error_outline,
                      actionLabel: AppLocalizations.of(context).retry,
                      onAction: () =>
                          context.read<ProductDetailsCubit>().retry(),
                    ),
                    ProductDetailsLoaded() => _DetailsContent(
                      loaded: state,
                      onAddToCart: onAddToCart,
                    ),
                  };
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailsHeader extends StatelessWidget {
  const _DetailsHeader();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final type = BosonTypeScale.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        IconButton(
          tooltip: l10n.back,
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/');
            }
          },
          icon: const BackButtonIcon(),
        ),
        Expanded(
          child: Text(
            l10n.productDetails,
            style: type.titleMd.copyWith(color: scheme.onSurface),
          ),
        ),
      ],
    );
  }
}

class _DetailsContent extends StatefulWidget {
  const _DetailsContent({required this.loaded, required this.onAddToCart});

  final ProductDetailsLoaded loaded;
  final void Function(String variantId, int quantity)? onAddToCart;

  @override
  State<_DetailsContent> createState() => _DetailsContentState();
}

class _DetailsContentState extends State<_DetailsContent> {
  late int _quantity;

  @override
  void initState() {
    super.initState();
    _quantity = _openingQuantity(widget.loaded.selection.variant);
  }

  @override
  void didUpdateWidget(covariant _DetailsContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    final previousId = oldWidget.loaded.selection.variant?.id;
    final next = widget.loaded.selection.variant;
    if (next?.id != previousId) {
      _quantity = _openingQuantity(next);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loaded = widget.loaded;
    final product = loaded.product;
    final selection = loaded.selection;
    final variant = selection.variant;
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    final description = product.description;
    final specs = product.specs;
    final stock = variant?.stock ?? 0;
    final limit = selectableQuantityLimit(stock);
    final variantId = variant?.id;
    final canAdd = variantId != null && stock > 0 && _quantity > 0;
    final addToCart = widget.onAddToCart;
    final VoidCallback? onAdd;
    if (canAdd && addToCart != null) {
      onAdd = () => addToCart(variantId, _quantity);
    } else {
      onAdd = null;
    }
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsetsDirectional.fromSTEB(
              BosonSpacing.pageMargin,
              0,
              BosonSpacing.pageMargin,
              BosonSpacing.xl,
            ),
            children: [
              ProductImageCarousel(
                key: ValueKey(variant?.id ?? 'none'),
                paths: variant == null ? const [] : variantImagePaths(variant),
                productName: product.name,
              ),
              const SizedBox(height: BosonSpacing.lg),
              Row(
                children: [
                  StockBadge(inStock: stock > 0, stockCount: stock),
                  const SizedBox(width: BosonSpacing.sm),
                  Flexible(child: RatingLabel(rating: product.rating)),
                ],
              ),
              const SizedBox(height: BosonSpacing.sm),
              Text(
                product.name,
                style: type.headlineMd.copyWith(color: scheme.onSurface),
              ),
              if (variant != null) ...[
                const SizedBox(height: BosonSpacing.sm),
                Text(
                  formatPiasters(variant.pricePiasters),
                  style: type.priceLg.copyWith(color: scheme.onSurface),
                ),
              ],
              if (selection.hasChoice) ...[
                const SizedBox(height: BosonSpacing.xl),
                _VariantCard(selection: selection),
              ],
              if (description != null) ...[
                const SizedBox(height: BosonSpacing.xl),
                Text(
                  l10n.description,
                  style: type.titleMd.copyWith(color: scheme.onSurface),
                ),
                const SizedBox(height: BosonSpacing.sm),
                Text(
                  description,
                  style: type.bodyMd.copyWith(color: scheme.onSurface),
                ),
              ],
              if (specs != null && specs.isNotEmpty) ...[
                const SizedBox(height: BosonSpacing.xl),
                _Specifications(specs: specs),
              ],
            ],
          ),
        ),
        _PurchaseBar(
          productId: product.id,
          productName: product.name,
          quantity: _quantity,
          canDecrease: _quantity > 1,
          canIncrease: _quantity >= 1 && _quantity < limit,
          canAdd: canAdd,
          onDecrease: () => setState(() => _quantity -= 1),
          onIncrease: () => setState(() => _quantity += 1),
          onAdd: onAdd,
        ),
      ],
    );
  }
}

int _openingQuantity(ProductVariant? variant) {
  if (variant == null || variant.stock <= 0) {
    return 0;
  }
  return 1;
}

class _VariantCard extends StatelessWidget {
  const _VariantCard({required this.selection});

  final VariantSelection selection;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final colors = selection.colors;
    final sizes = selection.sizes;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsetsDirectional.all(BosonSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (colors.isNotEmpty)
              _VariantAxis(
                title: l10n.variantColor,
                selected: selection.color,
                options: colors,
                selectedFill: scheme.primary,
                selectedForeground: scheme.onPrimary,
                onSelected: (value) =>
                    context.read<ProductDetailsCubit>().selectColor(value),
              ),
            if (colors.isNotEmpty && sizes.isNotEmpty)
              const SizedBox(height: BosonSpacing.lg),
            if (sizes.isNotEmpty)
              _VariantAxis(
                title: l10n.variantStorage,
                selected: selection.storageOrSize,
                options: sizes,
                selectedFill: scheme.secondaryContainer,
                selectedForeground: scheme.onSecondaryContainer,
                onSelected: (value) =>
                    context.read<ProductDetailsCubit>().selectSize(value),
              ),
          ],
        ),
      ),
    );
  }
}

class _VariantAxis extends StatelessWidget {
  const _VariantAxis({
    required this.title,
    required this.selected,
    required this.options,
    required this.selectedFill,
    required this.selectedForeground,
    required this.onSelected,
  });

  final String title;
  final String? selected;
  final List<VariantOption> options;
  final Color selectedFill;
  final Color selectedForeground;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    final value = selected;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(title, style: type.titleMd.copyWith(color: scheme.onSurface)),
            const SizedBox(width: BosonSpacing.sm),
            if (value != null)
              Expanded(
                child: Text(
                  value,
                  textAlign: TextAlign.end,
                  overflow: TextOverflow.ellipsis,
                  style: type.bodyMd.copyWith(color: scheme.onSurface),
                ),
              ),
          ],
        ),
        const SizedBox(height: BosonSpacing.sm),
        Wrap(
          spacing: BosonSpacing.sm,
          runSpacing: BosonSpacing.sm,
          children: [
            for (final option in options)
              _VariantChip(
                label: option.value,
                selected: option.value == selected,
                enabled: option.isEnabled,
                selectedFill: selectedFill,
                selectedForeground: selectedForeground,
                onSelected: () => onSelected(option.value),
              ),
          ],
        ),
      ],
    );
  }
}

class _VariantChip extends StatelessWidget {
  const _VariantChip({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.selectedFill,
    required this.selectedForeground,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final bool enabled;
  final Color selectedFill;
  final Color selectedForeground;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    final chip = ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      selectedColor: selectedFill,
      backgroundColor: scheme.surfaceContainer,
      labelStyle: type.labelSm.copyWith(
        color: selected ? selectedForeground : scheme.onSurface,
      ),
      onSelected: enabled ? (_) => onSelected() : null,
    );
    if (enabled) {
      return chip;
    }
    return Opacity(opacity: 0.4, child: chip);
  }
}

class _PurchaseBar extends StatelessWidget {
  const _PurchaseBar({
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.canDecrease,
    required this.canIncrease,
    required this.canAdd,
    required this.onDecrease,
    required this.onIncrease,
    required this.onAdd,
  });

  final String productId;
  final String productName;
  final int quantity;
  final bool canDecrease;
  final bool canIncrease;
  final bool canAdd;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(
          BosonSpacing.pageMargin,
          BosonSpacing.sm,
          BosonSpacing.pageMargin,
          BosonSpacing.sm,
        ),
        child: Row(
          children: [
            _QuantityStepper(
              productName: productName,
              quantity: quantity,
              canDecrease: canDecrease,
              canIncrease: canIncrease,
              onDecrease: onDecrease,
              onIncrease: onIncrease,
            ),
            const SizedBox(width: BosonSpacing.md),
            Expanded(
              child: FilledButton(
                onPressed: onAdd,
                child: Text(canAdd ? l10n.addToCart : l10n.outOfStock),
              ),
            ),
            WishlistButton(productId: productId, productName: productName),
          ],
        ),
      ),
    );
  }
}

class _QuantityStepper extends StatelessWidget {
  const _QuantityStepper({
    required this.productName,
    required this.quantity,
    required this.canDecrease,
    required this.canIncrease,
    required this.onDecrease,
    required this.onIncrease,
  });

  final String productName;
  final int quantity;
  final bool canDecrease;
  final bool canIncrease;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    return Semantics(
      container: true,
      label: l10n.quantityFor(productName),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(BosonRadii.full),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _StepperButton(
              tooltip: l10n.decreaseQuantity,
              icon: Icons.remove,
              enabled: canDecrease,
              onPressed: onDecrease,
            ),
            SizedBox(
              width: BosonSpacing.xxl,
              child: Text(
                '$quantity',
                textAlign: TextAlign.center,
                style: type.monoSm.copyWith(color: scheme.onSurface),
              ),
            ),
            _StepperButton(
              tooltip: l10n.increaseQuantity,
              icon: Icons.add,
              enabled: canIncrease,
              onPressed: onIncrease,
            ),
          ],
        ),
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  const _StepperButton({
    required this.tooltip,
    required this.icon,
    required this.enabled,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final button = IconButton(
      tooltip: tooltip,
      onPressed: enabled ? onPressed : null,
      icon: Icon(icon),
    );
    if (enabled) {
      return button;
    }
    return Opacity(opacity: 0.4, child: button);
  }
}

class _Specifications extends StatelessWidget {
  const _Specifications({required this.specs});

  final Map<String, String> specs;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    final entries = specs.entries.toList(growable: false);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsetsDirectional.all(BosonSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppLocalizations.of(context).specifications,
              style: type.titleMd.copyWith(color: scheme.onSurface),
            ),
            const SizedBox(height: BosonSpacing.md),
            for (var index = 0; index < entries.length; index++) ...[
              if (index > 0) const Divider(),
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  vertical: BosonSpacing.sm,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 2,
                      child: Text(
                        entries[index].key,
                        style: type.bodyMd.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Text(
                        entries[index].value,
                        textAlign: TextAlign.end,
                        style: type.bodyMd.copyWith(color: scheme.onSurface),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
