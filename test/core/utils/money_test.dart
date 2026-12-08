import 'package:boson/core/utils/money.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('formatPiasters', () {
    test('formats 5000 piasters as 50.00 EGP', () {
      expect(formatPiasters(5000), '50.00 EGP');
    });

    test('formats zero as 0.00 EGP', () {
      expect(formatPiasters(0), '0.00 EGP');
    });

    test('pads a single piaster to two decimal places', () {
      expect(formatPiasters(1), '0.01 EGP');
    });

    test('pads a tenth of a pound', () {
      expect(formatPiasters(10), '0.10 EGP');
    });

    test('formats 99 piasters below one pound', () {
      expect(formatPiasters(99), '0.99 EGP');
    });

    test('formats one pound as 1.00 EGP', () {
      expect(formatPiasters(100), '1.00 EGP');
    });

    test('keeps the remainder beside the pounds', () {
      expect(formatPiasters(101), '1.01 EGP');
    });

    test('groups thousands with the en decimal format', () {
      expect(formatPiasters(1234567), '12,345.67 EGP');
    });

    test('throws ArgumentError for a negative amount', () {
      expect(() => formatPiasters(-1), throwsArgumentError);
    });
  });
}
