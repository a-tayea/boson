import 'package:boson/features/profile/domain/entities/profile.dart';

/// Reads a `profiles` row.
///
/// Throws [FormatException] when a column has the wrong shape. The message
/// is the column name, not the row. A blank optional field is treated as
/// absent. Id text uses the 8-4-4-4-12 hex shape, either case.
Profile parseProfile(Map<String, dynamic> row) {
  return Profile(
    id: _requiredId(row, 'id'),
    fullName: _optionalText(row, 'full_name'),
    phone: _optionalText(row, 'phone'),
    addressLine: _optionalText(row, 'address_line'),
    city: _optionalText(row, 'city'),
    area: _optionalText(row, 'area'),
  );
}

/// 8-4-4-4-12 hex, either case. Same shape as the catalog id check.
bool _isProfileId(String value) => _profileId.hasMatch(value);

final RegExp _profileId = RegExp(
  '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\$',
  caseSensitive: false,
);

String _requiredId(Map<String, dynamic> row, String field) {
  final value = row[field];
  if (value is! String || !_isProfileId(value)) {
    throw FormatException(field);
  }
  return value;
}

String? _optionalText(Map<String, dynamic> row, String field) {
  final value = row[field];
  if (value == null) {
    return null;
  }
  if (value is! String) {
    throw FormatException(field);
  }
  final trimmed = value.trim();
  if (trimmed.isEmpty) {
    return null;
  }
  return trimmed;
}
