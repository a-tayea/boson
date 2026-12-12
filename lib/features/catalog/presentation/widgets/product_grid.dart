import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/features/catalog/domain/entities/product_listing.dart';
import 'package:boson/features/catalog/presentation/widgets/product_card.dart';
import 'package:flutter/widgets.dart';

/// Two cards per row. Each row sizes to its text, so scaling does not clip.
class ProductGrid extends StatelessWidget {
  /// Creates a grid for [products].
  const ProductGrid({
    required this.products,
    required this.imageUrlFor,
    required this.onOpen,
    super.key,
  });

  /// Listings already filtered by the bloc.
  final List<ProductListing> products;

  /// Resolves a relative thumbnail key.
  final String? Function(String? path) imageUrlFor;

  /// Opens the product with [id].
  final void Function(String id) onOpen;

  @override
  Widget build(BuildContext context) {
    final rows = (products.length + 1) ~/ 2;
    return SliverPadding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        BosonSpacing.pageMargin,
        0,
        BosonSpacing.pageMargin,
        BosonSpacing.xl,
      ),
      sliver: SliverList.builder(
        itemCount: rows,
        itemBuilder: (context, index) {
          final left = products[index * 2];
          final rightIndex = index * 2 + 1;
          final right = rightIndex < products.length
              ? products[rightIndex]
              : null;
          return Padding(
            padding: EdgeInsetsDirectional.only(
              bottom: index == rows - 1 ? 0 : BosonSpacing.md,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _card(left)),
                const SizedBox(width: BosonSpacing.md),
                Expanded(
                  child: right == null ? const SizedBox.shrink() : _card(right),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _card(ProductListing listing) {
    return ProductCard(
      key: ValueKey(listing.id),
      listing: listing,
      imageUrl: imageUrlFor(listing.thumbnailPath),
      onOpen: () => onOpen(listing.id),
    );
  }
}
