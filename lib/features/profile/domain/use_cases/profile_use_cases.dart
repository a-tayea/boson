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

/// Writes profile fields.
///
/// [call] writes phone, address line, city, and area. [saveProfile] also
/// writes `full_name`. Both normalize a non-empty phone, trim text fields,
/// and store a blank value as null. An empty phone is allowed. Invalid
/// phone or an over-length field is [ValidationFailure] and does not reach
/// the repository. [call] does not write `full_name`.
final class UpdateProfile {
  /// Creates a use case that calls [repository].
  const UpdateProfile(this._repository);

  final ProfileRepository _repository;

  /// Full name maximum, matching the column CHECK.
  static const fullNameMaxLength = 100;

  /// Address line maximum, matching the column CHECK.
  static const addressLineMaxLength = 200;

  /// City maximum, matching the column CHECK.
  static const cityMaxLength = 100;

  /// Area maximum, matching the column CHECK.
  static const areaMaxLength = 100;

  /// Returns the stored profile, or a validation failure.
  ///
  /// Writes the delivery columns only. `full_name` is left unchanged.
  Future<Result<Profile>> call({
    required String? phone,
    required String? addressLine,
    required String? city,
    required String? area,
  }) {
    final stored = _storedDelivery(
      phone: phone,
      addressLine: addressLine,
      city: city,
      area: area,
    );
    if (stored is Err<_StoredDelivery>) {
      return Future<Result<Profile>>.value(Err(stored.failure));
    }
    final fields = (stored as Ok<_StoredDelivery>).value;
    return _repository.updateDelivery(
      phone: fields.phone,
      addressLine: fields.addressLine,
      city: fields.city,
      area: fields.area,
    );
  }

  /// Writes `full_name` and the delivery columns.
  ///
  /// Empty [fullName], phone, and address fields are valid. A blank name is
  /// stored as null.
  Future<Result<Profile>> saveProfile({
    required String? fullName,
    required String? phone,
    required String? addressLine,
    required String? city,
    required String? area,
  }) {
    final storedName = _storedText(fullName, maxLength: fullNameMaxLength);
    if (storedName is Err<String?>) {
      return Future<Result<Profile>>.value(Err(storedName.failure));
    }
    final stored = _storedDelivery(
      phone: phone,
      addressLine: addressLine,
      city: city,
      area: area,
    );
    if (stored is Err<_StoredDelivery>) {
      return Future<Result<Profile>>.value(Err(stored.failure));
    }
    final fields = (stored as Ok<_StoredDelivery>).value;
    return _repository.updateProfile(
      fullName: (storedName as Ok<String?>).value,
      phone: fields.phone,
      addressLine: fields.addressLine,
      city: fields.city,
      area: fields.area,
    );
  }
}

final class _StoredDelivery {
  const _StoredDelivery({
    required this.phone,
    required this.addressLine,
    required this.city,
    required this.area,
  });

  final String? phone;
  final String? addressLine;
  final String? city;
  final String? area;
}

Result<_StoredDelivery> _storedDelivery({
  required String? phone,
  required String? addressLine,
  required String? city,
  required String? area,
}) {
  final storedPhone = _storedPhone(phone);
  if (storedPhone is Err<String?>) {
    return Err(storedPhone.failure);
  }
  final storedAddress = _storedText(
    addressLine,
    maxLength: UpdateProfile.addressLineMaxLength,
  );
  if (storedAddress is Err<String?>) {
    return Err(storedAddress.failure);
  }
  final storedCity = _storedText(city, maxLength: UpdateProfile.cityMaxLength);
  if (storedCity is Err<String?>) {
    return Err(storedCity.failure);
  }
  final storedArea = _storedText(area, maxLength: UpdateProfile.areaMaxLength);
  if (storedArea is Err<String?>) {
    return Err(storedArea.failure);
  }
  return Ok(
    _StoredDelivery(
      phone: (storedPhone as Ok<String?>).value,
      addressLine: (storedAddress as Ok<String?>).value,
      city: (storedCity as Ok<String?>).value,
      area: (storedArea as Ok<String?>).value,
    ),
  );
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
