/// The Home or category route [path] loads, or null for every other path.
///
/// Only `/` and `/category/<slug>` are list locations. A product route is
/// not one, so opening a product and coming back does not look like a new
/// list destination.
String? catalogListLocation(String path) {
  if (path == '/') {
    return '/';
  }
  final segments = path.split('/');
  if (segments.length != 3 ||
      segments[0].isNotEmpty ||
      segments[1] != 'category' ||
      segments[2].isEmpty) {
    return null;
  }
  return path;
}
