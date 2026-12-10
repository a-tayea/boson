import 'package:boson/features/auth/presentation/auth_form_validation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('email', () {
    test('accepts a trimmed address', () {
      expect(isAcceptableAuthEmail('  a@b.co  '), isTrue);
    });

    test('rejects an address without a domain dot', () {
      expect(isAcceptableAuthEmail('a@b'), isFalse);
      expect(isAcceptableAuthEmail('not-an-email'), isFalse);
      expect(isAcceptableAuthEmail(''), isFalse);
    });
  });

  group('login password', () {
    test('accepts any non-empty password', () {
      expect(loginPasswordIssue('x'), isNull);
      expect(loginPasswordIssue('short'), isNull);
    });

    test('rejects an empty password', () {
      expect(loginPasswordIssue(''), AuthPasswordIssue.empty);
    });
  });

  group('new password', () {
    test('accepts 8 characters with no character class', () {
      expect(newPasswordIssue('!!!!!!!!'), isNull);
      expect(newPasswordIssue('abcdefgh'), isNull);
    });

    test('rejects fewer than 8 characters', () {
      expect(newPasswordIssue(''), AuthPasswordIssue.tooShort);
      expect(newPasswordIssue('abcdefg'), AuthPasswordIssue.tooShort);
    });
  });

  group('confirm password', () {
    test('matches only an equal non-empty value', () {
      expect(
        authPasswordsMatch(password: 'abcdefgh', confirm: 'abcdefgh'),
        isTrue,
      );
      expect(
        authPasswordsMatch(password: 'abcdefgh', confirm: 'abcdefgH'),
        isFalse,
      );
      expect(authPasswordsMatch(password: 'abcdefgh', confirm: ''), isFalse);
    });
  });
}
