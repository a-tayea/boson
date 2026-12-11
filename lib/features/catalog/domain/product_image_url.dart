/// Public object prefix for the `product-images` bucket.
const _publicObjectPrefix = '/storage/v1/object/public/product-images/';

/// Builds the public URL for a relative product-image key.
///
/// The stored value stays a storage key. The same seed then works locally
/// and on the hosted project. [supabaseUrl] is the project URL, without the
/// storage path. One trailing slash on [supabaseUrl] is removed.
///
/// Throws [ArgumentError] when [supabaseUrl] or [path] is empty, when [path]
/// starts with `/`, or when [path] already contains `://`.
String buildProductImageUrl({
  required String supabaseUrl,
  required String path,
}) {
  final base = supabaseUrl.trim();
  if (base.isEmpty) {
    throw ArgumentError.value(
      supabaseUrl,
      'supabaseUrl',
      'Supabase URL must be non-empty.',
    );
  }
  final relative = path.trim();
  if (relative.isEmpty) {
    throw ArgumentError.value(path, 'path', 'Image path must be non-empty.');
  }
  if (relative.startsWith('/') || relative.contains('://')) {
    throw ArgumentError.value(
      path,
      'path',
      'Image path must be a relative storage key.',
    );
  }
  final root = base.endsWith('/') ? base.substring(0, base.length - 1) : base;
  return '$root$_publicObjectPrefix$relative';
}
