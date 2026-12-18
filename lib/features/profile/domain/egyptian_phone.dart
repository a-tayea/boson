/// Outcome of [normalizeEgyptianPhone].
sealed class EgyptianPhone {
  const EgyptianPhone();
}

/// The input was empty after spaces and dashes were removed.
final class EmptyEgyptianPhone extends EgyptianPhone {
  /// Creates the empty result.
  const EmptyEgyptianPhone();

  @override
  bool operator ==(Object other) => other is EmptyEgyptianPhone;

  @override
  int get hashCode => runtimeType.hashCode;
}

/// A stored `+20` mobile.
final class CanonicalEgyptianPhone extends EgyptianPhone {
  /// Creates a canonical number.
  const CanonicalEgyptianPhone(this.value);

  /// `+20` plus `10`, `11`, `12`, or `15` and eight digits.
  final String value;

  @override
  bool operator ==(Object other) {
    return other is CanonicalEgyptianPhone && other.value == value;
  }

  @override
  int get hashCode => value.hashCode;
}

/// The input is not an accepted Egyptian mobile.
final class InvalidEgyptianPhone extends EgyptianPhone {
  /// Creates the invalid result.
  const InvalidEgyptianPhone();

  @override
  bool operator ==(Object other) => other is InvalidEgyptianPhone;

  @override
  int get hashCode => runtimeType.hashCode;
}

final _localMobile = RegExp(r'^01(0|1|2|5)[0-9]{8}$');
final _canonicalMobile = RegExp(r'^\+20(10|11|12|15)[0-9]{8}$');

/// Strips spaces and dashes, then accepts a local or `+20` Egyptian mobile.
///
/// `01012345678` and `+201012345678` become `+201012345678`. Empty after
/// stripping is [EmptyEgyptianPhone]. Any other leftover character, prefix,
/// or length is [InvalidEgyptianPhone].
EgyptianPhone normalizeEgyptianPhone(String input) {
  final stripped = input.replaceAll(' ', '').replaceAll('-', '');
  if (stripped.isEmpty) {
    return const EmptyEgyptianPhone();
  }
  if (_localMobile.hasMatch(stripped)) {
    return CanonicalEgyptianPhone('+20${stripped.substring(1)}');
  }
  if (_canonicalMobile.hasMatch(stripped)) {
    return CanonicalEgyptianPhone(stripped);
  }
  return const InvalidEgyptianPhone();
}
