/// PostgREST profile reads and writes.
///
/// Methods return decoded rows and let client exceptions propagate. The
/// repository maps those exceptions and turns rows into entities.
abstract interface class ProfileRemoteDataSource {
  /// The signed-in user's `profiles` row, or null when none is visible.
  Future<Map<String, dynamic>?> fetchProfile();

  /// Updates the delivery columns and returns the stored row.
  ///
  /// [phone], [addressLine], [city], and [area] are sent as given. A null
  /// value clears that column. `full_name` is not included.
  Future<Map<String, dynamic>> updateDelivery({
    required String? phone,
    required String? addressLine,
    required String? city,
    required String? area,
  });

  /// Updates `full_name` and the delivery columns and returns the stored row.
  ///
  /// [fullName], [phone], [addressLine], [city], and [area] are sent as given.
  /// A null value clears that column.
  Future<Map<String, dynamic>> updateProfile({
    required String? fullName,
    required String? phone,
    required String? addressLine,
    required String? city,
    required String? area,
  });
}
