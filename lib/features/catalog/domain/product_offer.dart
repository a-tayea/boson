import 'package:boson/features/catalog/domain/entities/product_variant.dart';

/// From-price, stock, and hero for a product's active variants.
///
/// The listing view already stores these for cards. Details loads variants,
/// so the screen derives the same three values here.
final class ProductOffer {
  /// Creates an offer. [minPricePiasters] and [heroPath] are null when
  /// [variants] was empty.
  const ProductOffer({
    required this.minPricePiasters,
    required this.inStock,
    required this.heroPath,
  });

  /// Lowest active-variant price, in piasters.
  final int? minPricePiasters;

  /// True when any active variant has stock.
  final bool inStock;

  /// Relative hero key, or null when the cheapest variant has no image.
  final String? heroPath;

  @override
  bool operator ==(Object other) {
    return other is ProductOffer &&
        other.minPricePiasters == minPricePiasters &&
        other.inStock == inStock &&
        other.heroPath == heroPath;
  }

  @override
  int get hashCode => Object.hash(minPricePiasters, inStock, heroPath);
}

/// The offer for [variants], using the listing view's cheapest-variant rule.
///
/// Order is `price_piasters`, then `id`. Canonical uuid text sorts the same
/// way as the SQL `uuid` order because the hyphens sit at the same indexes.
/// The hero is that variant's first `image_paths` entry, or its
/// `thumbnail_path` when the array is empty.
ProductOffer productOffer(List<ProductVariant> variants) {
  if (variants.isEmpty) {
    return const ProductOffer(
      minPricePiasters: null,
      inStock: false,
      heroPath: null,
    );
  }
  var cheapest = variants.first;
  for (final variant in variants.skip(1)) {
    final byPrice = variant.pricePiasters.compareTo(cheapest.pricePiasters);
    final closerId = variant.id.compareTo(cheapest.id) < 0;
    if (byPrice < 0 || (byPrice == 0 && closerId)) {
      cheapest = variant;
    }
  }
  final images = cheapest.imagePaths;
  return ProductOffer(
    minPricePiasters: cheapest.pricePiasters,
    inStock: variants.any((variant) => variant.stock > 0),
    heroPath: images.isEmpty ? cheapest.thumbnailPath : images.first,
  );
}
