/// Initials for the Profile identity card.
///
/// Uses the first letters of the first and last words of [fullName]. A
/// single word uses its first letter. A blank name falls back to the first
/// letter of the email local-part. The result is uppercase.
String profileInitials({required String? fullName, required String email}) {
  final name = fullName?.trim() ?? '';
  if (name.isNotEmpty) {
    final parts = name
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.length == 1) {
      return _firstLetter(parts.first);
    }
    return '${_firstLetter(parts.first)}${_firstLetter(parts.last)}';
  }
  final local = email.split('@').first.trim();
  if (local.isEmpty) {
    return '';
  }
  return _firstLetter(local);
}

/// Joins the present address line and city with a comma.
///
/// Returns null when both are blank so the card can show empty copy or an
/// area-only line.
String? profileAddressLine({
  required String? addressLine,
  required String? city,
}) {
  final parts = <String>[
    if (addressLine != null && addressLine.trim().isNotEmpty)
      addressLine.trim(),
    if (city != null && city.trim().isNotEmpty) city.trim(),
  ];
  if (parts.isEmpty) {
    return null;
  }
  return parts.join(', ');
}

String _firstLetter(String value) {
  if (value.isEmpty) {
    return '';
  }
  return value.substring(0, 1).toUpperCase();
}
