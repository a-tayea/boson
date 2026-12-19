import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/profile/domain/egyptian_phone.dart';
import 'package:boson/features/profile/domain/entities/profile.dart';
import 'package:boson/features/profile/domain/repositories/profile_repository.dart';

/// Loads the signed-in user's profile.
///
/// Forwards to [ProfileRepository]. The cubit calls this instead of Supabase.
final class GetProfile {
  /// Creates a use case that calls [repository].
  const GetProfile(this._repository);

  final ProfileRepository _repository;

  /// Returns the repository result.
  Future<Result<Profile>> call() => _repository.getProfile();
}

/// Writes phone, address line, city, and area.
///
/// Normalizes a non-empty phone, trims the address fields, and stores a
/// blank value as null. An empty phone is allowed. Invalid phone or an
/// over-length field is [ValidationFailure] and does not reach the
/// repository. `full_name` is not written.
final class UpdateProfile {
  /// Creates a use case that calls [repository].
  const UpdateProfile(this._repository);

  final ProfileRepository _repository;

  /// Address line maximum, matching the column CHECK.
  static const addressLineMaxLength = 200;

  /// City maximum, matching the column CHECK.
  static const cityMaxLength = 100;

  /// Area maximum, matching the column CHECK.
  static const areaMaxLength = 100;

  /// Returns the stored profile, or a validation failure.
  Future<Result<Profile>> call({
    required String? phone,
    required String? addressLine,
    required String? city,
    required String? area,
  }) {
    final storedPhone = _storedPhone(phone);
    if (storedPhone is Err<String?>) {
      return Future<Result<Profile>>.value(Err(storedPhone.failure));
    }
    final storedAddress = _storedText(
      addressLine,
      maxLength: addressLineMaxLength,
    );
    if (storedAddress is Err<String?>) {
      return Future<Result<Profile>>.value(Err(storedAddress.failure));
    }
    final storedCity = _storedText(city, maxLength: cityMaxLength);
    if (storedCity is Err<String?>) {
      return Future<Result<Profile>>.value(Err(storedCity.failure));
    }
    final storedArea = _storedText(area, maxLength: areaMaxLength);
    if (storedArea is Err<String?>) {
      return Future<Result<Profile>>.value(Err(storedArea.failure));
    }
    return _repository.updateDelivery(
      phone: (storedPhone as Ok<String?>).value,
      addressLine: (storedAddress as Ok<String?>).value,
      city: (storedCity as Ok<String?>).value,
      area: (storedArea as Ok<String?>).value,
    );
  }
}

Result<String?> _storedPhone(String? phone) {
  if (phone == null) {
    return const Ok(null);
  }
  return switch (normalizeEgyptianPhone(phone)) {
    EmptyEgyptianPhone() => const Ok(null),
    CanonicalEgyptianPhone(:final value) => Ok(value),
    InvalidEgyptianPhone() => const Err(ValidationFailure()),
  };
}

Result<String?> _storedText(String? value, {required int maxLength}) {
  if (value == null) {
    return const Ok(null);
  }
  final trimmed = value.trim();
  if (trimmed.isEmpty) {
    return const Ok(null);
  }
  if (trimmed.length > maxLength) {
    return const Err(ValidationFailure());
  }
  return Ok(trimmed);
}
