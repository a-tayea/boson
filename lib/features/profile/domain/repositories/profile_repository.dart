import 'package:boson/core/error/result.dart';
import 'package:boson/features/profile/domain/entities/profile.dart';

/// Authenticated profile reads and writes, mapped to [Result].
///
/// Implementations catch database exceptions at this boundary. There is no
/// insert or delete. The signup trigger creates the row.
abstract interface class ProfileRepository {
  /// The signed-in user's profile.
  ///
  /// A missing row is [NotFoundFailure]. RLS already limits the select to
  /// the current user.
  Future<Result<Profile>> getProfile();

  /// Writes the delivery columns and returns the stored profile.
  ///
  /// [phone], [addressLine], [city], and [area] are stored as given. A null
  /// value clears that column. [fullName] is not written.
  Future<Result<Profile>> updateDelivery({
    required String? phone,
    required String? addressLine,
    required String? city,
    required String? area,
  });

  /// Writes `full_name` and the delivery columns and returns the stored
  /// profile.
  ///
  /// [fullName], [phone], [addressLine], [city], and [area] are stored as
  /// given. A null value clears that column.
  Future<Result<Profile>> updateProfile({
    required String? fullName,
    required String? phone,
    required String? addressLine,
    required String? city,
    required String? area,
  });
}
