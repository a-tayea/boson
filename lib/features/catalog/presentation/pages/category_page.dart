import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/features/catalog/domain/catalog_filters.dart';
import 'package:boson/features/catalog/domain/entities/category.dart';
import 'package:boson/features/catalog/presentation/bloc/home_product_list_bloc.dart';
import 'package:boson/features/catalog/presentation/bloc/product_list_event.dart';
import 'package:boson/features/catalog/presentation/bloc/product_list_state.dart';
import 'package:boson/features/catalog/presentation/catalog_image_urls.dart';
import 'package:boson/features/catalog/presentation/catalog_list_body.dart';
import 'package:boson/features/catalog/presentation/catalog_refresh.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_feedback.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_filter_sheet.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_list_controls.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_paged_view.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_skeleton.dart';
import 'package:boson/features/catalog/presentation/widgets/category_chip_bar.dart';
import 'package:boson/features/catalog/presentation/widgets/product_grid.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

/// One category. Chips change the slug. Sort and filters stay on this list.
class CategoryPage extends StatelessWidget {
  /// Creates the category screen. The slug comes from the route.
  const CategoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final slug = GoRouterState.of(context).pathParameters['slug'] ?? '';
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: BlocBuilder<HomeProductListBloc, ProductListState>(
          builder: (context, state) {
            final body = catalogListBody(state);
            if (state is ProductListFailure && state.categorySlug == slug) {
              return Column(
                children: [
                  const _BackToHome(),
                  Expanded(
                    child: CatalogFeedback(
                      title: AppLocalizations.of(context).catalogLoadFailed,
                      icon: Icons.error_outline,
                      actionLabel: AppLocalizations.of(context).retry,
                      onAction: () {
                        context.read<HomeProductListBloc>().add(
                          const ProductListRetried(),
                        );
                      },
                    ),
                  ),
                ],
              );
            }
            if (body != null && body.categorySlug == slug) {
              return _CategoryBody(slug: slug, body: body);
            }
            return const Column(
              children: [
                _BackToHome(),
                Expanded(child: CatalogListSkeleton(showsCategories: false)),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _CategoryBody extends StatelessWidget {
  const _CategoryBody({required this.slug, required this.body});

  final String slug;
  final CatalogListBody body;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final categories = body.categories;
    final products = body.products;
    final matched = _categoryFor(categories, slug);
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    final filtered = body.filters != CatalogFilters.empty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _BackToHome(),
        if (matched != null)
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              BosonSpacing.pageMargin,
              0,
              BosonSpacing.pageMargin,
              BosonSpacing.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  matched.name,
                  style: type.headlineSm.copyWith(color: scheme.onSurface),
                ),
                Text(
                  l10n.productCount(products.length),
                  style: type.caption.copyWith(color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        if (matched != null)
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              BosonSpacing.pageMargin,
              0,
              BosonSpacing.pageMargin,
              BosonSpacing.md,
            ),
            child: Wrap(
              spacing: BosonSpacing.sm,
              runSpacing: BosonSpacing.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                CatalogSortMenu(
                  sort: body.sort,
                  onChanged: (sort) {
                    context.read<HomeProductListBloc>().add(
                      ProductListSortChanged(sort),
                    );
                  },
                ),
                CatalogFiltersButton(
                  count: catalogFilterCount(body.filters, countCategory: false),
                  onPressed: () {
                    showCatalogFilterSheet(
                      context: context,
                      applied: body.filters,
                      categories: categories,
                      includeCategory: false,
                      searchText: body.searchQuery,
                      lockedCategoryId: matched.id,
                      onApply: (filters) {
                        if (!context.mounted) {
                          return;
                        }
                        context.read<HomeProductListBloc>().add(
                          ProductListFiltersChanged(filters),
                        );
                      },
                      onClear: () {
                        if (!context.mounted) {
                          return;
                        }
                        context.read<HomeProductListBloc>().add(
                          const ProductListFiltersCleared(),
                        );
                      },
                    );
                  },
                ),
              ],
            ),
          ),
        if (categories.isNotEmpty)
          CategoryChipBar(
            categories: categories,
            selectedSlug: slug,
            onSelected: (next) {
              context.go('/category/${Uri.encodeComponent(next)}');
            },
          ),
        const SizedBox(height: BosonSpacing.md),
        Expanded(
          child: matched == null
              ? CatalogRefreshableEmpty(
                  onRefresh: () =>
                      refreshCatalogList(context.read<HomeProductListBloc>()),
                  refreshFailureBanner: body.refreshFailure == null
                      ? null
                      : CatalogRefreshFailureBanner(
                          onRetry: () {
                            context.read<HomeProductListBloc>().add(
                              const ProductListRefreshRequested(),
                            );
                          },
                        ),
                  child: CatalogFeedback(
                    title: l10n.categoryNotFound,
                    icon: Icons.category_outlined,
                  ),
                )
              : products.isEmpty
              ? CatalogRefreshableEmpty(
                  onRefresh: () =>
                      refreshCatalogList(context.read<HomeProductListBloc>()),
                  refreshFailureBanner: body.refreshFailure == null
                      ? null
                      : CatalogRefreshFailureBanner(
                          onRetry: () {
                            context.read<HomeProductListBloc>().add(
                              const ProductListRefreshRequested(),
                            );
                          },
                        ),
                  child: CatalogFeedback(
                    title: filtered ? l10n.noMatchingProducts : l10n.noProducts,
                    icon: filtered
                        ? Icons.search_off
                        : Icons.devices_other_outlined,
                    actionLabel: filtered ? l10n.clearFilters : null,
                    onAction: filtered
                        ? () {
                            context.read<HomeProductListBloc>().add(
                              const ProductListFiltersCleared(),
                            );
                          }
                        : null,
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () =>
                      refreshCatalogList(context.read<HomeProductListBloc>()),
                  child: CatalogPagedView(
                    itemCount: products.length,
                    generation: body.generation,
                    hasMore: body.hasMore,
                    canRequest: body.canRequest,
                    footer: body.footer,
                    onLoadMore: () {
                      context.read<HomeProductListBloc>().add(
                        const ProductListLoadMore(),
                      );
                    },
                    onRetry: () {
                      context.read<HomeProductListBloc>().add(
                        const ProductListRetried(),
                      );
                    },
                    slivers: [
                      if (body.refreshFailure != null)
                        SliverToBoxAdapter(
                          child: CatalogRefreshFailureBanner(
                            onRetry: () {
                              context.read<HomeProductListBloc>().add(
                                const ProductListRefreshRequested(),
                              );
                            },
                          ),
                        ),
                      ProductGrid(
                        products: products,
                        imageUrlFor: context.read<CatalogImageUrls>().urlFor,
                        onOpen: (id) => context.push('/product/$id'),
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

class _BackToHome extends StatelessWidget {
  const _BackToHome();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: IconButton(
        tooltip: AppLocalizations.of(context).backToHome,
        onPressed: () => context.go('/'),
        icon: const BackButtonIcon(),
      ),
    );
  }
}

Category? _categoryFor(List<Category> categories, String slug) {
  for (final category in categories) {
    if (category.slug == slug) {
      return category;
    }
  }
  return null;
}
