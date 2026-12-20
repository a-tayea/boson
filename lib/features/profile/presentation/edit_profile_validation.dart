import 'package:boson/features/profile/domain/egyptian_phone.dart';
import 'package:boson/features/profile/domain/use_cases/profile_use_cases.dart';

/// Why an edit-profile field cannot be saved.
enum EditProfileFieldIssue {
  /// Trimmed text is longer than the column CHECK.
  tooLong,

  /// A non-empty phone is not a local or `+20` Egyptian mobile.
  invalidPhone,
}

/// Blank is allowed. A trimmed name longer than the column CHECK is not.
EditProfileFieldIssue? editProfileFullNameIssue(String value) {
  return _optionalTextIssue(value, maxLength: UpdateProfile.fullNameMaxLength);
}

/// Blank is allowed. A non-empty value must normalize to a canonical mobile.
EditProfileFieldIssue? editProfilePhoneIssue(String value) {
  return switch (normalizeEgyptianPhone(value)) {
    EmptyEgyptianPhone() || CanonicalEgyptianPhone() => null,
    InvalidEgyptianPhone() => EditProfileFieldIssue.invalidPhone,
  };
}

/// Blank is allowed. A trimmed line longer than the column CHECK is not.
EditProfileFieldIssue? editProfileAddressLineIssue(String value) {
  return _optionalTextIssue(
    value,
    maxLength: UpdateProfile.addressLineMaxLength,
  );
}

/// Blank is allowed. A trimmed city longer than the column CHECK is not.
EditProfileFieldIssue? editProfileCityIssue(String value) {
  return _optionalTextIssue(value, maxLength: UpdateProfile.cityMaxLength);
}

/// Blank is allowed. A trimmed area longer than the column CHECK is not.
EditProfileFieldIssue? editProfileAreaIssue(String value) {
  return _optionalTextIssue(value, maxLength: UpdateProfile.areaMaxLength);
}

EditProfileFieldIssue? _optionalTextIssue(
  String value, {
  required int maxLength,
}) {
  if (value.trim().length > maxLength) {
    return EditProfileFieldIssue.tooLong;
  }
  return null;
}
