import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/core/widgets/boson_glyph.dart';
import 'package:boson/features/catalog/domain/catalog_filters.dart';
import 'package:boson/features/catalog/domain/entities/category.dart';
import 'package:boson/features/catalog/domain/product_list_sort.dart';
import 'package:boson/features/catalog/presentation/bloc/product_list_event.dart';
import 'package:boson/features/catalog/presentation/bloc/product_list_state.dart';
import 'package:boson/features/catalog/presentation/bloc/search_product_list_bloc.dart';
import 'package:boson/features/catalog/presentation/catalog_image_urls.dart';
import 'package:boson/features/catalog/presentation/catalog_list_body.dart';
import 'package:boson/features/catalog/presentation/catalog_refresh.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_feedback.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_filter_sheet.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_list_controls.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_paged_view.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_skeleton.dart';
import 'package:boson/features/catalog/presentation/widgets/product_grid.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

/// Search. The field stays while the first page reloads.
///
/// The bloc starts idle. This page sends [ProductListRequested] once, and
/// only while the state is still initial. A null slug clears the query,
/// the filters, and the sort, so a later visit must not send it again.
/// The branch stays mounted, which is what makes the one shot enough.
class SearchPage extends StatefulWidget {
  /// Creates the search screen.
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _query = TextEditingController();
  var _sort = ProductListSort.newest;
  var _filters = CatalogFilters.empty;
  List<Category> _categories = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final bloc = context.read<SearchProductListBloc>();
      if (bloc.state is ProductListInitial) {
        bloc.add(const ProductListRequested());
      }
    });
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _remember(CatalogListBody? body) {
    if (body == null) {
      return;
    }
    _sort = body.sort;
    _filters = body.filters;
    _categories = body.categories;
  }

  void _onSort(ProductListSort sort) {
    setState(() => _sort = sort);
    context.read<SearchProductListBloc>().add(ProductListSortChanged(sort));
  }

  void _openFilters() {
    final bloc = context.read<SearchProductListBloc>();
    showCatalogFilterSheet(
      context: context,
      applied: _filters,
      categories: _categories,
      includeCategory: true,
      searchText: _query.text,
      lockedCategoryId: null,
      onApply: (filters) {
        if (!mounted) {
          return;
        }
        setState(() => _filters = filters);
        bloc.add(ProductListFiltersChanged(filters));
      },
      onClear: () {
        if (!mounted) {
          return;
        }
        setState(() => _filters = CatalogFilters.empty);
        bloc.add(const ProductListFiltersCleared());
      },
    );
  }

  void _clearQuery() {
    _query.clear();
    context.read<SearchProductListBloc>().add(
      const ProductListSearchChanged(''),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: BlocBuilder<SearchProductListBloc, ProductListState>(
          builder: (context, state) {
            final body = catalogListBody(state);
            _remember(body);
            return Column(
              children: [
                _SearchHeader(
                  controller: _query,
                  sort: _sort,
                  filterCount: catalogFilterCount(
                    _filters,
                    countCategory: true,
                  ),
                  onQuery: (value) {
                    context.read<SearchProductListBloc>().add(
                      ProductListSearchChanged(value),
                    );
                  },
                  onClearQuery: _clearQuery,
                  onSort: _onSort,
                  onFilters: _openFilters,
                ),
                Expanded(child: _results(context, state, body)),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _results(
    BuildContext context,
    ProductListState state,
    CatalogListBody? body,
  ) {
    final l10n = AppLocalizations.of(context);
    if (state is ProductListFailure) {
      return CatalogFeedback(
        title: l10n.catalogLoadFailed,
        glyph: BosonGlyphs.alert,
        actionLabel: l10n.retry,
        onAction: () {
          context.read<SearchProductListBloc>().add(const ProductListRetried());
        },
      );
    }
    if (body == null) {
      return const CatalogListSkeleton(
        showsCategories: false,
        showsHeading: false,
      );
    }
    if (body.products.isEmpty) {
      final searching = body.searchQuery.length >= 2;
      final filtered = body.filters != CatalogFilters.empty;
      final unmatched = searching || filtered;
      return CatalogRefreshableEmpty(
        onRefresh: () =>
            refreshCatalogList(context.read<SearchProductListBloc>()),
        refreshFailureBanner: body.refreshFailure == null
            ? null
            : CatalogRefreshFailureBanner(
                onRetry: () {
                  context.read<SearchProductListBloc>().add(
                    const ProductListRefreshRequested(),
                  );
                },
              ),
        child: CatalogFeedback(
          title: unmatched ? l10n.noMatchingProducts : l10n.noProducts,
          glyph: unmatched ? BosonGlyphs.search : BosonGlyphs.parcel,
          actionLabel: filtered ? l10n.clearFilters : null,
          onAction: filtered
              ? () {
                  setState(() => _filters = CatalogFilters.empty);
                  context.read<SearchProductListBloc>().add(
                    const ProductListFiltersCleared(),
                  );
                }
              : null,
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: () =>
          refreshCatalogList(context.read<SearchProductListBloc>()),
      child: CatalogPagedView(
        itemCount: body.products.length,
        generation: body.generation,
        hasMore: body.hasMore,
        canRequest: body.canRequest,
        footer: body.footer,
        onLoadMore: () {
          context.read<SearchProductListBloc>().add(
            const ProductListLoadMore(),
          );
        },
        onRetry: () {
          context.read<SearchProductListBloc>().add(const ProductListRetried());
        },
        slivers: [
          if (body.refreshFailure != null)
            SliverToBoxAdapter(
              child: CatalogRefreshFailureBanner(
                onRetry: () {
                  context.read<SearchProductListBloc>().add(
                    const ProductListRefreshRequested(),
                  );
                },
              ),
            ),
          ProductGrid(
            products: body.products,
            imageUrlFor: context.read<CatalogImageUrls>().urlFor,
            onOpen: (id) => context.push('/product/$id'),
          ),
        ],
      ),
    );
  }
}

class _SearchHeader extends StatelessWidget {
  const _SearchHeader({
    required this.controller,
    required this.sort,
    required this.filterCount,
    required this.onQuery,
    required this.onClearQuery,
    required this.onSort,
    required this.onFilters,
  });

  final TextEditingController controller;
  final ProductListSort sort;
  final int filterCount;
  final ValueChanged<String> onQuery;
  final VoidCallback onClearQuery;
  final ValueChanged<ProductListSort> onSort;
  final VoidCallback onFilters;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        BosonSpacing.pageMargin,
        BosonSpacing.lg,
        BosonSpacing.pageMargin,
        BosonSpacing.pageMargin,
      ),
      child: Column(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: scheme.surfaceContainer,
              borderRadius: BorderRadius.circular(BosonRadii.control),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: BosonSpacing.control,
              ),
              child: Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: 18,
                  end: BosonSpacing.xs,
                ),
                child: Row(
                  children: [
                    ExcludeSemantics(
                      child: Icon(
                        Icons.search,
                        size: 22,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(width: BosonSpacing.md),
                    Expanded(
                      child: TextField(
                        controller: controller,
                        onChanged: onQuery,
                        textInputAction: TextInputAction.search,
                        style: type.bodyLg.copyWith(color: scheme.onSurface),
                        decoration:
                            const InputDecoration(
                              isCollapsed: true,
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              errorBorder: InputBorder.none,
                              contentPadding: EdgeInsets.zero,
                              focusedErrorBorder: InputBorder.none,
                              constraints: BoxConstraints(),
                            ).copyWith(
                              hintText: l10n.searchCatalogHint,
                              hintStyle: type.bodyMd.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                      ),
                    ),
                    ValueListenableBuilder<TextEditingValue>(
                      valueListenable: controller,
                      builder: (context, value, _) {
                        if (value.text.isEmpty) {
                          return const SizedBox(width: BosonSpacing.md);
                        }
                        return IconButton(
                          tooltip: l10n.clearSearch,
                          onPressed: onClearQuery,
                          icon: const Icon(Icons.close, size: 20),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: BosonSpacing.md),
          Row(
            children: [
              CatalogFiltersButton(count: filterCount, onPressed: onFilters),
              const SizedBox(width: BosonSpacing.sm),
              CatalogSortMenu(sort: sort, onChanged: onSort),
            ],
          ),
        ],
      ),
    );
  }
}
