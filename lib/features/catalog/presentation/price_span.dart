import 'package:boson/features/catalog/domain/entities/product_listing.dart';

/// Whole-pound ends of a price slider.
///
/// Pounds are derived from `min_price_piasters`. The lower end is floored
/// and the upper end is ceiled, so every listing still sits inside the span.
final class PriceSpan {
  /// Creates a span. [maxPounds] may equal [minPounds].
  const PriceSpan({required this.minPounds, required this.maxPounds});

  /// Lowest from-price, in whole pounds.
  final int minPounds;

  /// Highest from-price, in whole pounds.
  final int maxPounds;

  /// A [RangeSlider] needs a non-zero range.
  bool get canSlide => maxPounds > minPounds;

  @override
  bool operator ==(Object other) {
    return other is PriceSpan &&
        other.minPounds == minPounds &&
        other.maxPounds == maxPounds;
  }

  @override
  int get hashCode => Object.hash(minPounds, maxPounds);
}

/// The pound span of [listings], or null when there is nothing to bound.
PriceSpan? priceSpanFromListings(List<ProductListing> listings) {
  if (listings.isEmpty) {
    return null;
  }
  var minPiasters = listings.first.minPricePiasters;
  var maxPiasters = minPiasters;
  for (final listing in listings.skip(1)) {
    final price = listing.minPricePiasters;
    if (price < minPiasters) {
      minPiasters = price;
    }
    if (price > maxPiasters) {
      maxPiasters = price;
    }
  }
  return PriceSpan(
    minPounds: minPiasters ~/ 100,
    maxPounds: (maxPiasters + 99) ~/ 100,
  );
}

/// Price predicate for a draft slider, or null bounds for the full span.
///
/// A span that cannot slide sends no predicate. Thumbs on both ends send
/// no predicate. Any narrower pair sends both bounds, in piasters.
({int? minPricePiasters, int? maxPricePiasters}) appliedPriceBounds({
  required PriceSpan span,
  required int minPounds,
  required int maxPounds,
}) {
  if (!span.canSlide ||
      (minPounds <= span.minPounds && maxPounds >= span.maxPounds)) {
    return (minPricePiasters: null, maxPricePiasters: null);
  }
  final minimum = minPounds.clamp(span.minPounds, span.maxPounds);
  final maximum = maxPounds.clamp(span.minPounds, span.maxPounds);
  if (minimum > maximum) {
    return (minPricePiasters: null, maxPricePiasters: null);
  }
  return (minPricePiasters: minimum * 100, maxPricePiasters: maximum * 100);
}
