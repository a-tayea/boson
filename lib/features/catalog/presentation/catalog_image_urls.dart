import 'package:boson/features/catalog/domain/product_image_url.dart';

/// Turns a relative product-image key into a public URL.
///
/// The project URL is fixed at startup. Widgets do not read the Supabase
/// client, whose URL fields are private.
final class CatalogImageUrls {
  /// Creates a builder for [supabaseUrl].
  const CatalogImageUrls(this.supabaseUrl);

  /// Project URL, without the storage path.
  final String supabaseUrl;

  /// The public URL for [path], or null when there is no key.
  ///
  /// A blank key is missing. A path the URL builder rejects is a bad stored
  /// value and still throws.
  String? urlFor(String? path) {
    final relative = path?.trim();
    if (relative == null || relative.isEmpty) {
      return null;
    }
    return buildProductImageUrl(supabaseUrl: supabaseUrl, path: relative);
  }
}
