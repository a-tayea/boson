import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/core/utils/money.dart';
import 'package:boson/features/catalog/domain/entities/product_listing.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_image.dart';
import 'package:boson/features/catalog/presentation/widgets/rating_label.dart';
import 'package:boson/features/catalog/presentation/widgets/stock_badge.dart';
import 'package:boson/features/wishlist/presentation/widgets/wishlist_button.dart';
import 'package:flutter/material.dart';

/// One catalog card. The card body opens the product. The heart does not.
class ProductCard extends StatelessWidget {
  /// Creates a card for [listing].
  const ProductCard({
    required this.listing,
    required this.imageUrl,
    required this.onOpen,
    super.key,
  });

  /// Listing row. The subtitle is not a variant label.
  final ProductListing listing;

  /// Public thumbnail URL, or null when the listing has no key.
  final String? imageUrl;

  /// Opens the product. The page chooses push.
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: Stack(
        children: [
          InkWell(
            onTap: onOpen,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AspectRatio(
                  aspectRatio: 4 / 3,
                  child: ExcludeSemantics(
                    child: ColoredBox(
                      color: scheme.surfaceDim,
                      child: CatalogImage(url: imageUrl),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsetsDirectional.all(BosonSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        listing.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: type.titleSm.copyWith(color: scheme.onSurface),
                      ),
                      const SizedBox(height: BosonSpacing.xs),
                      RatingLabel(rating: listing.rating),
                      const SizedBox(height: BosonSpacing.sm),
                      StockBadge(inStock: listing.inStock),
                      const SizedBox(height: BosonSpacing.sm),
                      Text(
                        formatPiasters(listing.minPricePiasters),
                        style: type.priceSm.copyWith(color: scheme.onSurface),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          PositionedDirectional(
            top: BosonSpacing.xs,
            end: BosonSpacing.xs,
            child: Material(
              color: scheme.surface,
              shape: CircleBorder(
                side: BorderSide(color: scheme.outlineVariant),
              ),
              clipBehavior: Clip.antiAlias,
              child: WishlistButton(
                productId: listing.id,
                productName: listing.name,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
