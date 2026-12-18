import 'package:boson/features/profile/domain/egyptian_phone.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a local mobile becomes the canonical +20 form', () {
    expect(
      normalizeEgyptianPhone('01012345678'),
      const CanonicalEgyptianPhone('+201012345678'),
    );
  });

  test('a canonical mobile stays canonical', () {
    expect(
      normalizeEgyptianPhone('+201012345678'),
      const CanonicalEgyptianPhone('+201012345678'),
    );
  });

  test('spaces and dashes are stripped before matching', () {
    expect(
      normalizeEgyptianPhone('010 1234 5678'),
      const CanonicalEgyptianPhone('+201012345678'),
    );
    expect(
      normalizeEgyptianPhone('010-1234-5678'),
      const CanonicalEgyptianPhone('+201012345678'),
    );
    expect(
      normalizeEgyptianPhone('+20 10 1234 5678'),
      const CanonicalEgyptianPhone('+201012345678'),
    );
    expect(
      normalizeEgyptianPhone('+20-10-1234-5678'),
      const CanonicalEgyptianPhone('+201012345678'),
    );
  });

  test('each accepted prefix is canonical', () {
    expect(
      normalizeEgyptianPhone('01112345678'),
      const CanonicalEgyptianPhone('+201112345678'),
    );
    expect(
      normalizeEgyptianPhone('01212345678'),
      const CanonicalEgyptianPhone('+201212345678'),
    );
    expect(
      normalizeEgyptianPhone('01512345678'),
      const CanonicalEgyptianPhone('+201512345678'),
    );
    expect(
      normalizeEgyptianPhone('+201112345678'),
      const CanonicalEgyptianPhone('+201112345678'),
    );
    expect(
      normalizeEgyptianPhone('+201212345678'),
      const CanonicalEgyptianPhone('+201212345678'),
    );
    expect(
      normalizeEgyptianPhone('+201512345678'),
      const CanonicalEgyptianPhone('+201512345678'),
    );
  });

  test('empty and blank input are empty', () {
    expect(normalizeEgyptianPhone(''), const EmptyEgyptianPhone());
    expect(normalizeEgyptianPhone('   '), const EmptyEgyptianPhone());
    expect(normalizeEgyptianPhone('--'), const EmptyEgyptianPhone());
    expect(normalizeEgyptianPhone(' - '), const EmptyEgyptianPhone());
  });

  test('a wrong prefix is invalid', () {
    expect(normalizeEgyptianPhone('01312345678'), const InvalidEgyptianPhone());
    expect(normalizeEgyptianPhone('01412345678'), const InvalidEgyptianPhone());
    expect(
      normalizeEgyptianPhone('+201312345678'),
      const InvalidEgyptianPhone(),
    );
    expect(
      normalizeEgyptianPhone('201012345678'),
      const InvalidEgyptianPhone(),
    );
  });

  test('a wrong length is invalid', () {
    expect(normalizeEgyptianPhone('0101234567'), const InvalidEgyptianPhone());
    expect(
      normalizeEgyptianPhone('010123456789'),
      const InvalidEgyptianPhone(),
    );
    expect(
      normalizeEgyptianPhone('+20101234567'),
      const InvalidEgyptianPhone(),
    );
    expect(
      normalizeEgyptianPhone('+2010123456789'),
      const InvalidEgyptianPhone(),
    );
  });

  test('leftover punctuation is invalid', () {
    expect(
      normalizeEgyptianPhone('(010)12345678'),
      const InvalidEgyptianPhone(),
    );
    expect(
      normalizeEgyptianPhone('010.1234.5678'),
      const InvalidEgyptianPhone(),
    );
    expect(
      normalizeEgyptianPhone('+20(10)12345678'),
      const InvalidEgyptianPhone(),
    );
  });
}
