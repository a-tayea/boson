import 'dart:math';

import 'package:boson/features/catalog/domain/entities/collection_equality.dart';
import 'package:boson/features/catalog/domain/entities/product_variant.dart';

/// Stock at or below this, and at least 1, is the low-stock band.
///
/// The catalog seed uses 5 as that cutoff.
const int lowStockAtMost = 5;

/// Most units one selection can ask for. The cart cap reuses this.
const int maxSelectableQuantity = 10;

/// How many units the resolved variant has, for the details badge.
///
/// The count for [lowStock] is the variant's own stock. List cards stay on
/// the boolean badge and do not use this.
enum StockLabel {
  /// No units. Also the label when the product has no variants.
  outOfStock,

  /// Stock from 1 through [lowStockAtMost].
  lowStock,

  /// Stock above [lowStockAtMost].
  inStock,
}

/// The badge for [stock]. Zero or less is [StockLabel.outOfStock].
StockLabel stockLabelFor(int stock) {
  if (stock <= 0) {
    return StockLabel.outOfStock;
  }
  if (stock <= lowStockAtMost) {
    return StockLabel.lowStock;
  }
  return StockLabel.inStock;
}

/// Upper bound of a stepper for [stock].
///
/// Zero or less cannot be ordered. A positive stock stops at
/// [maxSelectableQuantity].
int selectableQuantityLimit(int stock) {
  if (stock <= 0) {
    return 0;
  }
  return min(stock, maxSelectableQuantity);
}

/// Hero key for [variant].
///
/// The first image wins. The thumbnail is the fallback when the image list
/// is empty, and that thumbnail may itself be null. This is the listing
/// offer's rule applied to the resolved row. The offer can point at an
/// out-of-stock row, so selection does not call it.
String? variantHeroPath(ProductVariant variant) {
  final images = variant.imagePaths;
  return images.isEmpty ? variant.thumbnailPath : images.first;
}

/// Display keys for the details carousel.
///
/// Non-empty [ProductVariant.imagePaths] win, in stored order. An empty
/// list falls back to the thumbnail as a one-item list. Both missing is
/// empty, and the carousel then shows one empty well.
List<String> variantImagePaths(ProductVariant variant) {
  final images = variant.imagePaths;
  if (images.isNotEmpty) {
    return images;
  }
  final thumbnail = variant.thumbnailPath;
  if (thumbnail == null) {
    return const [];
  }
  return [thumbnail];
}

/// One color or storage chip.
final class VariantOption {
  /// Creates a chip. [isEnabled] is false when it cannot be tapped.
  const VariantOption({required this.value, required this.isEnabled});

  /// Axis label. A missing axis is an empty list, not a null chip.
  final String value;

  /// False for a missing pair and for a pair with no stock.
  final bool isEnabled;

  @override
  bool operator ==(Object other) {
    return other is VariantOption &&
        other.value == value &&
        other.isEnabled == isEnabled;
  }

  @override
  int get hashCode => Object.hash(value, isEnabled);
}

/// The resolved variant and the chips that describe it.
///
/// [color] and [storageOrSize] are copied from [variant]. A request that
/// cannot be honored is never left on this result. Both are null when
/// [variant] is null.
final class VariantSelection {
  /// Creates a selection. [colors] and [sizes] stay in chip order.
  const VariantSelection({
    required this.color,
    required this.storageOrSize,
    required this.variant,
    required this.colors,
    required this.sizes,
    required this.hasChoice,
  });

  /// Resolved color, or null when that axis is absent.
  final String? color;

  /// Resolved storage or size, or null when that axis is absent.
  final String? storageOrSize;

  /// Resolved row, or null when [variants] was empty.
  final ProductVariant? variant;

  /// Color chips, in order of the smallest variant id that carries each value.
  final List<VariantOption> colors;

  /// Size chips, enabled only for the resolved color.
  final List<VariantOption> sizes;

  /// True when more than one variant carries a real axis value.
  ///
  /// One variant hides the selector even when that row has a color and a
  /// size. An axis with a single value still shows when this is true.
  /// Empty chip lists also mean that axis does not exist.
  final bool hasChoice;

  @override
  bool operator ==(Object other) {
    return other is VariantSelection &&
        other.color == color &&
        other.storageOrSize == storageOrSize &&
        other.variant == variant &&
        listsEqual(other.colors, colors) &&
        listsEqual(other.sizes, sizes) &&
        other.hasChoice == hasChoice;
  }

  @override
  int get hashCode => Object.hash(
    color,
    storageOrSize,
    variant,
    Object.hashAll(colors),
    Object.hashAll(sizes),
    hasChoice,
  );
}

/// Resolves the selected variant for one product's active variants.
///
/// A null [color] is the default whenever any variant has a color, even if
/// [storageOrSize] was passed. Both fields null is the default for every
/// product shape. A null [storageOrSize] is the default only when no variant
/// has a size axis. The default is the cheapest variant with stock, then the
/// lower id. When every row is out of stock, that same order applies to all
/// of them.
///
/// A requested pair with stock is kept, so a size change does not change
/// color. A color that has some other in-stock size snaps to the first such
/// size in chip order. A color with no in-stock size resolves the default
/// instead. The result's axes are that resolved row's axes.
///
/// Chip order follows the smallest variant id for each value. The input list
/// is not reordered. Canonical uuid text sorts the same way as the SQL
/// `uuid` order because the hyphens sit at the same indexes.
VariantSelection resolveVariantSelection(
  List<ProductVariant> variants, {
  String? color,
  String? storageOrSize,
}) {
  if (variants.isEmpty) {
    return const VariantSelection(
      color: null,
      storageOrSize: null,
      variant: null,
      colors: [],
      sizes: [],
      hasChoice: false,
    );
  }

  final byId = List<ProductVariant>.of(variants)
    ..sort((a, b) => a.id.compareTo(b.id));
  final hasColorAxis = byId.any((variant) => variant.color != null);
  final hasSizeAxis = byId.any((variant) => variant.storageOrSize != null);
  final colorValues = _axisValues(byId, (variant) => variant.color);
  final sizeValues = _axisValues(byId, (variant) => variant.storageOrSize);
  final resolved = _resolveVariant(
    byId,
    hasColorAxis: hasColorAxis,
    hasSizeAxis: hasSizeAxis,
    sizes: sizeValues,
    color: color,
    storageOrSize: storageOrSize,
  );

  return VariantSelection(
    color: resolved.color,
    storageOrSize: resolved.storageOrSize,
    variant: resolved,
    colors: [
      for (final value in colorValues)
        VariantOption(
          value: value,
          isEnabled: byId.any(
            (variant) => variant.color == value && variant.stock > 0,
          ),
        ),
    ],
    sizes: [
      for (final value in sizeValues)
        VariantOption(
          value: value,
          isEnabled: byId.any(
            (variant) =>
                variant.color == resolved.color &&
                variant.storageOrSize == value &&
                variant.stock > 0,
          ),
        ),
    ],
    hasChoice: variants.length > 1 && (hasColorAxis || hasSizeAxis),
  );
}

/// Distinct non-null axis values, in the id order of [byId].
List<String> _axisValues(
  List<ProductVariant> byId,
  String? Function(ProductVariant variant) read,
) {
  final values = <String>[];
  for (final variant in byId) {
    final value = read(variant);
    if (value != null && !values.contains(value)) {
      values.add(value);
    }
  }
  return values;
}

ProductVariant _resolveVariant(
  List<ProductVariant> byId, {
  required bool hasColorAxis,
  required bool hasSizeAxis,
  required List<String> sizes,
  required String? color,
  required String? storageOrSize,
}) {
  // A missing color cannot name a pair. A missing size can, once a color
  // (or a size-only product) is already chosen.
  if ((hasColorAxis && color == null) ||
      (!hasColorAxis && storageOrSize == null)) {
    return _defaultVariant(byId);
  }

  final requestedColor = hasColorAxis ? color : null;
  final requestedSize = hasSizeAxis ? storageOrSize : null;
  final pair = _findPair(byId, requestedColor, requestedSize);
  if (pair != null && pair.stock > 0) {
    return pair;
  }

  final snapped = _firstInStockSize(byId, sizes, requestedColor);
  if (snapped != null) {
    return snapped;
  }
  return _defaultVariant(byId);
}

ProductVariant? _findPair(
  List<ProductVariant> byId,
  String? color,
  String? storageOrSize,
) {
  for (final variant in byId) {
    if (variant.color == color && variant.storageOrSize == storageOrSize) {
      return variant;
    }
  }
  return null;
}

/// First size in chip order whose pair with [color] has stock.
///
/// Chip order is global, so this is not the lowest id among that color's
/// own in-stock rows.
ProductVariant? _firstInStockSize(
  List<ProductVariant> byId,
  List<String> sizes,
  String? color,
) {
  for (final size in sizes) {
    final pair = _findPair(byId, color, size);
    if (pair != null && pair.stock > 0) {
      return pair;
    }
  }
  return null;
}

ProductVariant _defaultVariant(List<ProductVariant> variants) {
  final inStock = [
    for (final variant in variants)
      if (variant.stock > 0) variant,
  ];
  return _cheapest(inStock.isEmpty ? variants : inStock);
}

/// Cheapest [variants], then the lower id. [variants] is not empty.
ProductVariant _cheapest(List<ProductVariant> variants) {
  var cheapest = variants.first;
  for (final variant in variants.skip(1)) {
    final byPrice = variant.pricePiasters.compareTo(cheapest.pricePiasters);
    final closerId = variant.id.compareTo(cheapest.id) < 0;
    if (byPrice < 0 || (byPrice == 0 && closerId)) {
      cheapest = variant;
    }
  }
  return cheapest;
}
