import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/core/utils/money.dart';
import 'package:boson/core/widgets/boson_choice_chip.dart';
import 'package:boson/core/widgets/boson_glyph.dart';
import 'package:boson/core/widgets/boson_header.dart';
import 'package:boson/core/widgets/boson_stepper.dart';
import 'package:boson/core/widgets/price_text.dart';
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
      body: BlocBuilder<ProductDetailsCubit, ProductDetailsState>(
        builder: (context, state) {
          final l10n = AppLocalizations.of(context);
          final showsPhoto =
              state is ProductDetailsLoading || state is ProductDetailsLoaded;
          return Column(
            children: [
              _DetailsHeader(onStage: showsPhoto),
              Expanded(
                child: SafeArea(
                  top: false,
                  child: switch (state) {
                    ProductDetailsLoading() => const SingleChildScrollView(
                      child: ProductDetailsSkeleton(),
                    ),
                    ProductDetailsNotFound() => CatalogFeedback(
                      title: l10n.productNotFound,
                      glyph: BosonGlyphs.search,
                    ),
                    ProductDetailsFailure() => CatalogFeedback(
                      title: l10n.productLoadFailed,
                      glyph: BosonGlyphs.alert,
                      actionLabel: l10n.retry,
                      onAction: () =>
                          context.read<ProductDetailsCubit>().retry(),
                    ),
                    ProductDetailsLoaded() => _DetailsContent(
                      loaded: state,
                      onAddToCart: onAddToCart,
                    ),
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _DetailsHeader extends StatelessWidget {
  const _DetailsHeader({required this.onStage});

  /// Continues the stage of the photo below, up to the top of the screen.
  final bool onStage;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: onStage ? scheme.surfaceContainer : scheme.surface,
      child: SafeArea(
        bottom: false,
        child: BosonBackBar(
          tooltip: l10n.back,
          title: l10n.productDetails,
          onBack: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/');
            }
          },
        ),
      ),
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
            padding: EdgeInsets.zero,
            children: [
              ProductImageCarousel(
                key: ValueKey(variant?.id ?? 'none'),
                paths: variant == null ? const [] : variantImagePaths(variant),
                productName: product.name,
              ),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  BosonSpacing.pageMargin,
                  BosonSpacing.xl,
                  BosonSpacing.pageMargin,
                  BosonSpacing.xl,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: BosonSpacing.lg,
                      runSpacing: BosonSpacing.xs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        StockBadge(inStock: stock > 0, stockCount: stock),
                        RatingLabel(rating: product.rating),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      product.name,
                      style: type.headlineLg.copyWith(color: scheme.onSurface),
                    ),
                    if (variant != null) ...[
                      const SizedBox(height: 6),
                      PriceText(
                        formatPiasters(variant.pricePiasters),
                        style: type.priceLg.copyWith(color: scheme.onSurface),
                      ),
                    ],
                    if (selection.hasChoice) ...[
                      const SizedBox(height: 28),
                      _VariantChoices(selection: selection),
                    ],
                    if (description != null) ...[
                      const SizedBox(height: BosonSpacing.section),
                      Text(
                        l10n.description,
                        style: type.headlineSm.copyWith(
                          color: scheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: BosonSpacing.sm),
                      Text(
                        description,
                        style: type.bodyMd.copyWith(color: scheme.onSurface),
                      ),
                    ],
                    if (specs != null && specs.isNotEmpty) ...[
                      const SizedBox(height: BosonSpacing.xxl),
                      _Specifications(specs: specs),
                    ],
                  ],
                ),
              ),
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

class _VariantChoices extends StatelessWidget {
  const _VariantChoices({required this.selection});

  final VariantSelection selection;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = selection.colors;
    final sizes = selection.sizes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (colors.isNotEmpty)
          _VariantAxis(
            title: l10n.variantColor,
            selected: selection.color,
            options: colors,
            onSelected: (value) =>
                context.read<ProductDetailsCubit>().selectColor(value),
          ),
        if (colors.isNotEmpty && sizes.isNotEmpty)
          const SizedBox(height: BosonSpacing.xl),
        if (sizes.isNotEmpty)
          _VariantAxis(
            title: l10n.variantStorage,
            selected: selection.storageOrSize,
            options: sizes,
            onSelected: (value) =>
                context.read<ProductDetailsCubit>().selectSize(value),
          ),
      ],
    );
  }
}

class _VariantAxis extends StatelessWidget {
  const _VariantAxis({
    required this.title,
    required this.selected,
    required this.options,
    required this.onSelected,
  });

  final String title;
  final String? selected;
  final List<VariantOption> options;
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
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              title,
              style: type.titleSm.copyWith(
                fontWeight: FontWeight.w600,
                color: scheme.onSurface,
              ),
            ),
            const SizedBox(width: BosonSpacing.sm),
            if (value != null)
              Expanded(
                child: Text(
                  value,
                  textAlign: TextAlign.end,
                  overflow: TextOverflow.ellipsis,
                  style: type.bodySm.copyWith(color: scheme.onSurfaceVariant),
                ),
              ),
          ],
        ),
        const SizedBox(height: BosonSpacing.sm),
        Wrap(
          spacing: BosonSpacing.sm,
          runSpacing: BosonSpacing.xs,
          children: [
            for (final option in options)
              BosonChoiceChip(
                label: option.value,
                selected: option.value == selected,
                onSelected: option.isEnabled
                    ? (_) => onSelected(option.value)
                    : null,
              ),
          ],
        ),
      ],
    );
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
          BosonSpacing.md,
          BosonSpacing.sm,
          BosonSpacing.md,
        ),
        child: Row(
          children: [
            BosonStepper(
              productName: productName,
              quantity: quantity,
              onDecrease: canDecrease ? onDecrease : null,
              onIncrease: canIncrease ? onIncrease : null,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                onPressed: onAdd,
                style: const ButtonStyle(
                  padding: WidgetStatePropertyAll(
                    EdgeInsetsDirectional.symmetric(
                      horizontal: BosonSpacing.sm,
                    ),
                  ),
                ),
                child: Text(
                  canAdd ? l10n.addToCart : l10n.outOfStock,
                  textAlign: TextAlign.center,
                ),
              ),
            ),
            const SizedBox(width: BosonSpacing.xs),
            WishlistButton(productId: productId, productName: productName),
          ],
        ),
      ),
    );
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppLocalizations.of(context).specifications,
          style: type.headlineSm.copyWith(color: scheme.onSurface),
        ),
        const SizedBox(height: 6),
        for (var index = 0; index < entries.length; index++) ...[
          if (index > 0) const Divider(),
          Padding(
            padding: const EdgeInsetsDirectional.symmetric(vertical: 13),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 2,
                  child: Text(
                    entries[index].key,
                    style: type.bodyMd.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ),
                const SizedBox(width: BosonSpacing.lg),
                Expanded(
                  flex: 3,
                  child: Text(
                    entries[index].value,
                    textAlign: TextAlign.end,
                    style: type.bodyMd.copyWith(
                      fontWeight: FontWeight.w500,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
