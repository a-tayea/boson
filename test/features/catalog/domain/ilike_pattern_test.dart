import 'package:boson/features/catalog/domain/ilike_pattern.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('escapeIlike', () {
    test('escapes a backslash before percent and underscore', () {
      expect(escapeIlike(r'a\b'), r'a\\b');
      expect(escapeIlike('100%'), r'100\%');
      expect(escapeIlike('a_b'), r'a\_b');
      expect(escapeIlike('100%_a\\'), '100\\%\\_a\\\\');
    });
  });
}
