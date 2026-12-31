import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/core/widgets/boson_glyph.dart';
import 'package:boson/core/widgets/boson_wordmark.dart';
import 'package:boson/features/catalog/domain/entities/category.dart';
import 'package:boson/features/catalog/presentation/bloc/home_product_list_bloc.dart';
import 'package:boson/features/catalog/presentation/bloc/product_list_event.dart';
import 'package:boson/features/catalog/presentation/bloc/product_list_state.dart';
import 'package:boson/features/catalog/presentation/catalog_image_urls.dart';
import 'package:boson/features/catalog/presentation/catalog_list_body.dart';
import 'package:boson/features/catalog/presentation/catalog_refresh.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_feedback.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_paged_view.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_skeleton.dart';
import 'package:boson/features/catalog/presentation/widgets/category_card.dart';
import 'package:boson/features/catalog/presentation/widgets/product_card.dart';
import 'package:boson/features/catalog/presentation/widgets/product_grid.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

/// Home. The search bar opens the Search tab.
class HomePage extends StatelessWidget {
  /// Creates the home screen.
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: BlocBuilder<HomeProductListBloc, ProductListState>(
          builder: (context, state) {
            final body = catalogListBody(state);
            if (state is ProductListFailure && state.categorySlug == null) {
              return CatalogFeedback(
                title: AppLocalizations.of(context).catalogLoadFailed,
                glyph: BosonGlyphs.alert,
                actionLabel: AppLocalizations.of(context).retry,
                onAction: () {
                  context.read<HomeProductListBloc>().add(
                    const ProductListRetried(),
                  );
                },
              );
            }
            if (body != null && body.categorySlug == null) {
              return _HomeContent(body: body);
            }
            return const CatalogListSkeleton(showsCategories: true);
          },
        ),
      ),
    );
  }
}

class _HomeContent extends StatelessWidget {
  const _HomeContent({required this.body});

  final CatalogListBody body;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    final categories = body.categories;
    final products = body.products;
    final bloc = context.read<HomeProductListBloc>();
    final imageUrlFor = context.read<CatalogImageUrls>().urlFor;
    return RefreshIndicator(
      onRefresh: () => refreshCatalogList(bloc),
      child: CatalogPagedView(
        itemCount: products.length,
        generation: body.generation,
        hasMore: body.hasMore,
        canRequest: body.canRequest,
        footer: body.footer,
        onLoadMore: () {
          context.read<HomeProductListBloc>().add(const ProductListLoadMore());
        },
        onRetry: () {
          context.read<HomeProductListBloc>().add(const ProductListRetried());
        },
        slivers: [
          if (body.refreshFailure != null)
            SliverToBoxAdapter(
              child: CatalogRefreshFailureBanner(
                onRetry: () {
                  bloc.add(const ProductListRefreshRequested());
                },
              ),
            ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                BosonSpacing.pageMargin,
                BosonSpacing.lg,
                BosonSpacing.pageMargin,
                14,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const BosonWordmark(fontSize: 21),
                  const SizedBox(height: BosonSpacing.pageMargin),
                  const _SearchEntry(),
                  if (categories.isNotEmpty) ...[
                    const SizedBox(height: 30),
                    Text(
                      l10n.shopByCategory,
                      style: type.headlineSm.copyWith(color: scheme.onSurface),
                    ),
                    const SizedBox(height: 14),
                    _CategoryRow(categories: categories),
                  ],
                  const SizedBox(height: 34),
                  Text(
                    l10n.newestProducts,
                    style: type.headlineSm.copyWith(color: scheme.onSurface),
                  ),
                ],
              ),
            ),
          ),
          if (products.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: CatalogFeedback(title: l10n.noProducts),
            )
          else ...[
            SliverPadding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                BosonSpacing.pageMargin,
                0,
                BosonSpacing.pageMargin,
                BosonSpacing.xxl,
              ),
              sliver: SliverToBoxAdapter(
                child: ProductCard.featured(
                  key: ValueKey(products.first.id),
                  listing: products.first,
                  imageUrl: imageUrlFor(products.first.thumbnailPath),
                  onOpen: () => context.push('/product/${products.first.id}'),
                ),
              ),
            ),
            if (products.length > 1)
              ProductGrid(
                products: products.sublist(1),
                imageUrlFor: imageUrlFor,
                onOpen: (id) => context.push('/product/$id'),
              ),
          ],
        ],
      ),
    );
  }
}

class _SearchEntry extends StatelessWidget {
  const _SearchEntry();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    final hint = AppLocalizations.of(context).searchCatalogHint;
    return Semantics(
      button: true,
      label: hint,
      child: ExcludeSemantics(
        child: Material(
          color: scheme.surfaceContainer,
          borderRadius: BorderRadius.circular(BosonRadii.control),
          child: InkWell(
            borderRadius: BorderRadius.circular(BosonRadii.control),
            onTap: () => context.go('/search'),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: BosonSpacing.control,
              ),
              child: Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: 18,
                  vertical: BosonSpacing.sm,
                ),
                child: Row(
                  children: [
                    Icon(Icons.search, size: 22, color: scheme.onSurface),
                    const SizedBox(width: BosonSpacing.md),
                    Expanded(
                      child: Text(
                        hint,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: type.bodyMd.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({required this.categories});

  final List<Category> categories;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const columns = 3;
        const gap = 10.0;
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final category in categories)
              SizedBox(
                width: width,
                child: CategoryCard(
                  category: category,
                  onOpen: () {
                    context.go(
                      '/category/${Uri.encodeComponent(category.slug)}',
                    );
                  },
                ),
              ),
          ],
        );
      },
    );
  }
}
