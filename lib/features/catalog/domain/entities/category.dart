/// A catalog category row.
///
/// `parent_id` is unused in v1 and is not part of this value.
final class Category {
  /// Creates a category. [createdAt] is the row timestamp, in UTC.
  const Category({
    required this.id,
    required this.name,
    required this.slug,
    required this.createdAt,
  });

  /// Category id.
  final String id;

  /// Display name.
  final String name;

  /// Route slug, unique in the table.
  final String slug;

  /// Insert time. Home shows categories in this order.
  final DateTime createdAt;

  @override
  bool operator ==(Object other) {
    return other is Category &&
        other.id == id &&
        other.name == name &&
        other.slug == slug &&
        other.createdAt == createdAt;
  }

  @override
  int get hashCode => Object.hash(id, name, slug, createdAt);
}
