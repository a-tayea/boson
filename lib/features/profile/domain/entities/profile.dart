/// The signed-in user's delivery profile.
///
/// [fullName], [phone], [addressLine], [city], and [area] are null when the
/// column is null or blank. Checkout reads these fields and writes the
/// delivery columns. It does not write [fullName].
final class Profile {
  /// Creates a profile. [id] matches the auth user id.
  const Profile({
    required this.id,
    required this.fullName,
    required this.phone,
    required this.addressLine,
    required this.city,
    required this.area,
  });

  /// Auth user id. Matches `profiles.id`.
  final String id;

  /// Optional recipient name. At most 100 characters when present.
  final String? fullName;

  /// Canonical `+20` mobile, or null when unset.
  final String? phone;

  /// Delivery address line, or null when unset.
  final String? addressLine;

  /// Delivery city, or null when unset.
  final String? city;

  /// Optional area, or null when unset.
  final String? area;

  @override
  bool operator ==(Object other) {
    return other is Profile &&
        other.id == id &&
        other.fullName == fullName &&
        other.phone == phone &&
        other.addressLine == addressLine &&
        other.city == city &&
        other.area == area;
  }

  @override
  int get hashCode => Object.hash(id, fullName, phone, addressLine, city, area);
}
