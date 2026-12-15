import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/core/utils/money.dart';
import 'package:boson/features/catalog/domain/entities/product.dart';
import 'package:boson/features/catalog/domain/product_offer.dart';
import 'package:boson/features/catalog/presentation/catalog_image_urls.dart';
import 'package:boson/features/catalog/presentation/product_details_cubit.dart';
import 'package:boson/features/catalog/presentation/product_details_state.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_feedback.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_image.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_skeleton.dart';
import 'package:boson/features/catalog/presentation/widgets/rating_label.dart';
import 'package:boson/features/catalog/presentation/widgets/stock_badge.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

/// Read-only product. Variant controls, the carousel, and the cart are later.
class ProductDetailsPage extends StatelessWidget {
  /// Creates the details screen. The cubit is owned by the route.
  const ProductDetailsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const _DetailsBack(),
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
                    ProductDetailsLoaded(:final product) => _DetailsContent(
                      product: product,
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

class _DetailsBack extends StatelessWidget {
  const _DetailsBack();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: IconButton(
        tooltip: AppLocalizations.of(context).back,
        onPressed: () {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go('/');
          }
        },
        icon: const BackButtonIcon(),
      ),
    );
  }
}

class _DetailsContent extends StatelessWidget {
  const _DetailsContent({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    final offer = productOffer(product.variants);
    final price = offer.minPricePiasters;
    final description = product.description;
    final specs = product.specs;
    final heroUrl = context.read<CatalogImageUrls>().urlFor(offer.heroPath);
    return ListView(
      padding: const EdgeInsetsDirectional.fromSTEB(
        BosonSpacing.pageMargin,
        0,
        BosonSpacing.pageMargin,
        BosonSpacing.xl,
      ),
      children: [
        Semantics(
          label: product.name,
          image: true,
          child: ExcludeSemantics(
            child: AspectRatio(
              aspectRatio: 4 / 3,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: scheme.surfaceDim,
                  borderRadius: BorderRadius.circular(BosonRadii.lg),
                ),
                child: CatalogImage(url: heroUrl),
              ),
            ),
          ),
        ),
        const SizedBox(height: BosonSpacing.lg),
        Text(
          product.name,
          style: type.headlineMd.copyWith(color: scheme.onSurface),
        ),
        const SizedBox(height: BosonSpacing.sm),
        RatingLabel(rating: product.rating),
        if (price != null) ...[
          const SizedBox(height: BosonSpacing.sm),
          Text(
            formatPiasters(price),
            style: type.priceLg.copyWith(color: scheme.onSurface),
          ),
        ],
        const SizedBox(height: BosonSpacing.sm),
        StockBadge(inStock: offer.inStock),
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
