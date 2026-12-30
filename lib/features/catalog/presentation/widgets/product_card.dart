import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/core/utils/money.dart';
import 'package:boson/core/widgets/price_text.dart';
import 'package:boson/features/catalog/domain/entities/product_listing.dart';
import 'package:boson/features/catalog/presentation/widgets/product_stage.dart';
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
  }) : _featured = false;

  /// Creates a full-width card with a larger photo, for the top of Home.
  const ProductCard.featured({
    required this.listing,
    required this.imageUrl,
    required this.onOpen,
    super.key,
  }) : _featured = true;

  /// Listing row. The subtitle is not a variant label.
  final ProductListing listing;

  /// Public thumbnail URL, or null when the listing has no key.
  final String? imageUrl;

  /// Opens the product. The page chooses push.
  final VoidCallback onOpen;

  final bool _featured;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        InkWell(
          onTap: onOpen,
          borderRadius: BorderRadius.circular(
            _featured ? BosonRadii.xl : BosonRadii.stage,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ProductStage(
                imageUrl: imageUrl,
                aspectRatio: _featured ? 1 : 1 / 1.12,
                radius: _featured ? BosonRadii.xl : BosonRadii.stage,
                dimmed: !listing.inStock,
              ),
              if (_featured) _featuredText(context) else _text(context),
            ],
          ),
        ),
        PositionedDirectional(
          top: BosonSpacing.xs,
          end: BosonSpacing.xs,
          child: WishlistButton(
            productId: listing.id,
            productName: listing.name,
          ),
        ),
      ],
    );
  }

  Widget _text(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: BosonSpacing.md),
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
          PriceText(
            formatPiasters(listing.minPricePiasters),
            style: type.priceSm.copyWith(color: scheme.onSurface),
          ),
          const SizedBox(height: 6),
          RatingLabel(rating: listing.rating),
          const SizedBox(height: 3),
          StockBadge(inStock: listing.inStock),
        ],
      ),
    );
  }

  Widget _featuredText(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    final summary = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          listing.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: type.headlineSm.copyWith(color: scheme.onSurface),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 14,
          runSpacing: BosonSpacing.xs,
          children: [
            RatingLabel(rating: listing.rating),
            StockBadge(inStock: listing.inStock),
          ],
        ),
      ],
    );
    final price = PriceText(
      formatPiasters(listing.minPricePiasters),
      style: type.priceMd.copyWith(fontSize: 22, color: scheme.onSurface),
    );
    // With large text the price needs a line of its own.
    final largeText = MediaQuery.textScalerOf(context).scale(10) > 13;
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: BosonSpacing.lg),
      child: largeText
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                summary,
                const SizedBox(height: BosonSpacing.sm),
                price,
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(child: summary),
                const SizedBox(width: BosonSpacing.md),
                price,
              ],
            ),
    );
  }
}
