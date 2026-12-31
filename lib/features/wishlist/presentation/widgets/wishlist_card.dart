import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/core/utils/money.dart';
import 'package:boson/core/widgets/price_text.dart';
import 'package:boson/features/catalog/domain/entities/product_listing.dart';
import 'package:boson/features/catalog/presentation/widgets/product_stage.dart';
import 'package:boson/features/wishlist/presentation/widgets/wishlist_button.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// One saved product. Image, name, and **View product** open details.
///
/// The heart removes the product and does not open it. The card does not
/// choose a variant and does not add a cart line.
class WishlistCard extends StatelessWidget {
  /// Creates a card for [listing].
  const WishlistCard({
    required this.listing,
    required this.imageUrl,
    required this.onOpen,
    super.key,
  });

  /// Listing row shown on `/wishlist`.
  final ProductListing listing;

  /// Public thumbnail URL, or null when the listing has no key.
  final String? imageUrl;

  /// Opens the product. The page chooses push.
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Stack(
          children: [
            InkWell(
              onTap: onOpen,
              borderRadius: BorderRadius.circular(BosonRadii.stage),
              child: ProductStage(
                imageUrl: imageUrl,
                aspectRatio: 1 / 1.12,
                dimmed: !listing.inStock,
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
        ),
        const SizedBox(height: BosonSpacing.md),
        InkWell(
          onTap: onOpen,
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
            ],
          ),
        ),
        const Spacer(),
        const SizedBox(height: BosonSpacing.md),
        OutlinedButton(
          onPressed: onOpen,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, BosonSpacing.touchTarget),
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: BosonSpacing.sm,
            ),
          ),
          child: Text(l10n.viewProduct, textAlign: TextAlign.center),
        ),
      ],
    );
  }
}
