/// Element-wise equality for catalog lists.
///
/// [List] uses identity, so entity `==` has to walk variants and image paths.
bool listsEqual<T>(List<T> a, List<T> b) {
  if (identical(a, b)) {
    return true;
  }
  if (a.length != b.length) {
    return false;
  }
  for (var index = 0; index < a.length; index++) {
    if (a[index] != b[index]) {
      return false;
    }
  }
  return true;
}

/// Entry-wise equality for a specs map, including key order.
///
/// [Map] uses identity. Order is part of the value because the details screen
/// shows specs in the order the row stored them.
bool stringMapsEqual(Map<String, String>? a, Map<String, String>? b) {
  if (identical(a, b)) {
    return true;
  }
  if (a == null || b == null || a.length != b.length) {
    return false;
  }
  final aEntries = a.entries.toList();
  final bEntries = b.entries.toList();
  for (var index = 0; index < aEntries.length; index++) {
    final aEntry = aEntries[index];
    final bEntry = bEntries[index];
    if (aEntry.key != bEntry.key || aEntry.value != bEntry.value) {
      return false;
    }
  }
  return true;
}

/// Hash of a specs map that matches [stringMapsEqual].
int stringMapHash(Map<String, String>? map) {
  if (map == null) {
    return 0;
  }
  return Object.hashAll(
    map.entries.map((entry) => Object.hash(entry.key, entry.value)),
  );
}
