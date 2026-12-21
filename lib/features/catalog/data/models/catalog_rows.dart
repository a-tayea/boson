import 'package:boson/features/catalog/domain/catalog_id.dart';
import 'package:boson/features/catalog/domain/entities/category.dart';
import 'package:boson/features/catalog/domain/entities/product.dart';
import 'package:boson/features/catalog/domain/entities/product_listing.dart';
import 'package:boson/features/catalog/domain/entities/product_rating.dart';
import 'package:boson/features/catalog/domain/entities/product_variant.dart';
import 'package:boson/features/catalog/domain/entities/product_variant_listing.dart';

/// Reads a `categories` row.
///
/// Throws [FormatException] when a column has the wrong shape. The message
/// is the column name, not the row.
Category parseCategory(Map<String, dynamic> row) {
  return Category(
    id: _requiredId(row, 'id'),
    name: _requiredString(row, 'name'),
    slug: _requiredString(row, 'slug'),
    createdAt: _parseCreatedAt(row),
  );
}

/// Reads a `product_listing` row.
///
/// Throws [FormatException] when a column has the wrong shape.
ProductListing parseProductListing(Map<String, dynamic> row) {
  return ProductListing(
    id: _requiredId(row, 'id'),
    categoryId: _requiredId(row, 'category_id'),
    name: _requiredString(row, 'name'),
    description: _optionalString(row, 'description'),
    createdAt: _parseCreatedAt(row),
    rating: _parseRating(row),
    minPricePiasters: _positiveInt(row, 'min_price_piasters'),
    inStock: _requiredBool(row, 'in_stock'),
    thumbnailPath: _optionalRelativePath(row, 'thumbnail_path'),
  );
}

/// Reads a `products` row and its embedded `product_variants`.
///
/// Throws [FormatException] when a column, `specs`, or a variant has the
/// wrong shape. A product with no variants is returned with an empty list.
Product parseProduct(Map<String, dynamic> row) {
  return Product(
    id: _requiredId(row, 'id'),
    categoryId: _requiredId(row, 'category_id'),
    name: _requiredString(row, 'name'),
    description: _optionalString(row, 'description'),
    specs: _parseSpecs(row['specs']),
    rating: _parseRating(row),
    createdAt: _parseCreatedAt(row),
    variants: _parseVariants(row['product_variants']),
  );
}

/// Reads one `product_variants` row.
///
/// Throws [FormatException] when a column has the wrong shape. `color` and
/// `storage_or_size` may be null. A blank axis is rejected.
ProductVariant parseProductVariant(Map<String, dynamic> row) {
  return ProductVariant(
    id: _requiredId(row, 'id'),
    productId: _requiredId(row, 'product_id'),
    color: _optionalAxis(row, 'color'),
    storageOrSize: _optionalAxis(row, 'storage_or_size'),
    pricePiasters: _positiveInt(row, 'price_piasters'),
    stock: _nonNegativeInt(row, 'stock'),
    thumbnailPath: _optionalRelativePath(row, 'thumbnail_path'),
    imagePaths: _parseImagePaths(row['image_paths']),
  );
}

/// Reads one `product_variants` row and its embedded product name.
///
/// Throws [FormatException] when a variant column or the nested `products`
/// object has the wrong shape. `products` is many-to-one, so it must be a
/// map with a non-empty `name`. A missing, null, or list-shaped embed is
/// rejected.
ProductVariantListing parseProductVariantListing(Map<String, dynamic> row) {
  final variant = parseProductVariant(row);
  return ProductVariantListing(
    id: variant.id,
    productId: variant.productId,
    productName: _embeddedProductName(row['products']),
    color: variant.color,
    storageOrSize: variant.storageOrSize,
    pricePiasters: variant.pricePiasters,
    stock: variant.stock,
    thumbnailPath: variant.thumbnailPath,
    imagePaths: variant.imagePaths,
  );
}

String _embeddedProductName(Object? value) {
  if (value is! Map) {
    throw const FormatException('products');
  }
  return _requiredString(_stringKeyMap(value, 'products'), 'name');
}

String _requiredId(Map<String, dynamic> row, String field) {
  final value = _requiredString(row, field);
  if (!isCatalogId(value)) {
    throw FormatException(field);
  }
  return value;
}

String _requiredString(Map<String, dynamic> row, String field) {
  final value = row[field];
  if (value is! String || value.isEmpty) {
    throw FormatException(field);
  }
  return value;
}

String? _optionalString(Map<String, dynamic> row, String field) {
  final value = row[field];
  if (value == null) {
    return null;
  }
  if (value is! String) {
    throw FormatException(field);
  }
  return value;
}

String? _optionalAxis(Map<String, dynamic> row, String field) {
  final value = _optionalString(row, field);
  if (value != null && value.trim().isEmpty) {
    throw FormatException(field);
  }
  return value;
}

int _positiveInt(Map<String, dynamic> row, String field) {
  final value = row[field];
  if (value is! int || value <= 0) {
    throw FormatException(field);
  }
  return value;
}

int _nonNegativeInt(Map<String, dynamic> row, String field) {
  final value = row[field];
  if (value is! int || value < 0) {
    throw FormatException(field);
  }
  return value;
}

bool _requiredBool(Map<String, dynamic> row, String field) {
  final value = row[field];
  if (value is! bool) {
    throw FormatException(field);
  }
  return value;
}

/// A zoneless timestamp is local, so the instant would follow the machine.
/// `Z` and numeric offsets parse as UTC. `toUtc()` is not used.
DateTime _parseCreatedAt(Map<String, dynamic> row) {
  final value = row['created_at'];
  if (value is! String) {
    throw const FormatException('created_at');
  }
  final parsed = DateTime.tryParse(value);
  if (parsed == null || !parsed.isUtc) {
    throw const FormatException('created_at');
  }
  return parsed;
}

ProductRating _parseRating(Map<String, dynamic> row) {
  final count = row['rating_count'];
  if (count is! int || count < 0) {
    throw const FormatException('rating_count');
  }
  final average = _parseAverage(row['rating_avg']);
  final paired =
      (count == 0 && average == null) || (count > 0 && average != null);
  if (!paired) {
    throw const FormatException('rating_avg');
  }
  return ProductRating(average: average, count: count);
}

double? _parseAverage(Object? value) {
  if (value == null) {
    return null;
  }
  final double parsed;
  switch (value) {
    case final num number:
      parsed = number.toDouble();
    case final String text:
      final fromText = double.tryParse(text);
      if (fromText == null) {
        throw const FormatException('rating_avg');
      }
      parsed = fromText;
    default:
      throw const FormatException('rating_avg');
  }
  if (parsed < 0 || parsed > 5) {
    throw const FormatException('rating_avg');
  }
  return parsed;
}

Map<String, String>? _parseSpecs(Object? value) {
  if (value == null) {
    return null;
  }
  if (value is! Map) {
    throw const FormatException('specs');
  }
  final specs = <String, String>{};
  for (final entry in value.entries) {
    final key = entry.key;
    final item = entry.value;
    if (key is! String || item is! String) {
      throw const FormatException('specs');
    }
    specs[key] = item;
  }
  return Map.unmodifiable(specs);
}

List<ProductVariant> _parseVariants(Object? value) {
  if (value is! List) {
    throw const FormatException('product_variants');
  }
  final variants = <ProductVariant>[];
  for (final item in value) {
    if (item is! Map) {
      throw const FormatException('product_variants');
    }
    variants.add(parseProductVariant(_stringKeyMap(item, 'product_variants')));
  }
  return List.unmodifiable(variants);
}

Map<String, dynamic> _stringKeyMap(Map<dynamic, dynamic> value, String field) {
  final row = <String, dynamic>{};
  for (final entry in value.entries) {
    final key = entry.key;
    if (key is! String) {
      throw FormatException(field);
    }
    row[key] = entry.value;
  }
  return row;
}

List<String> _parseImagePaths(Object? value) {
  if (value is! List) {
    throw const FormatException('image_paths');
  }
  final paths = <String>[];
  for (final item in value) {
    paths.add(_relativePath(item, 'image_paths'));
  }
  return List.unmodifiable(paths);
}

String? _optionalRelativePath(Map<String, dynamic> row, String field) {
  final value = row[field];
  if (value == null) {
    return null;
  }
  return _relativePath(value, field);
}

String _relativePath(Object? value, String field) {
  if (value is! String) {
    throw FormatException(field);
  }
  final trimmed = value.trim();
  if (trimmed.isEmpty || trimmed.startsWith('/') || trimmed.contains('://')) {
    throw FormatException(field);
  }
  return trimmed;
}
