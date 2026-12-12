import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/features/catalog/domain/entities/category.dart';
import 'package:boson/features/catalog/domain/entities/product_listing.dart';
import 'package:boson/features/catalog/presentation/bloc/home_product_list_bloc.dart';
import 'package:boson/features/catalog/presentation/bloc/product_list_event.dart';
import 'package:boson/features/catalog/presentation/bloc/product_list_state.dart';
import 'package:boson/features/catalog/presentation/catalog_image_urls.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_feedback.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_skeleton.dart';
import 'package:boson/features/catalog/presentation/widgets/category_chip_bar.dart';
import 'package:boson/features/catalog/presentation/widgets/product_grid.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

/// One category. Chips change the slug. Sort and filters arrive later.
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
            return switch (state) {
              ProductListLoaded(:final categorySlug)
                  when categorySlug == slug =>
                _CategoryBody(
                  slug: slug,
                  categories: state.categories,
                  products: state.products,
                ),
              ProductListEmpty(:final categorySlug) when categorySlug == slug =>
                _CategoryBody(
                  slug: slug,
                  categories: state.categories,
                  products: const [],
                ),
              ProductListFailure(:final categorySlug)
                  when categorySlug == slug =>
                Column(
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
                ),
              _ => const Column(
                children: [
                  _BackToHome(),
                  Expanded(child: CatalogListSkeleton(showsCategories: false)),
                ],
              ),
            };
          },
        ),
      ),
    );
  }
}

class _CategoryBody extends StatelessWidget {
  const _CategoryBody({
    required this.slug,
    required this.categories,
    required this.products,
  });

  final String slug;
  final List<Category> categories;
  final List<ProductListing> products;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final matched = _categoryFor(categories, slug);
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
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
              ? CatalogFeedback(
                  title: l10n.categoryNotFound,
                  icon: Icons.category_outlined,
                )
              : products.isEmpty
              ? CatalogFeedback(title: l10n.noProducts)
              : CustomScrollView(
                  slivers: [
                    ProductGrid(
                      products: products,
                      imageUrlFor: context.read<CatalogImageUrls>().urlFor,
                      onOpen: (id) => context.push('/product/$id'),
                    ),
                  ],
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
