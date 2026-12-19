import 'package:boson/features/profile/domain/use_cases/profile_use_cases.dart';
import 'package:boson/features/profile/presentation/edit_profile_validation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('full name', () {
    test('accepts a blank name', () {
      expect(editProfileFullNameIssue(''), isNull);
      expect(editProfileFullNameIssue('   '), isNull);
    });

    test('accepts a name at the maximum length', () {
      expect(
        editProfileFullNameIssue('n' * UpdateProfile.fullNameMaxLength),
        isNull,
      );
    });

    test('rejects a name over the maximum length', () {
      expect(
        editProfileFullNameIssue('n' * (UpdateProfile.fullNameMaxLength + 1)),
        EditProfileFieldIssue.tooLong,
      );
    });
  });

  group('phone', () {
    test('accepts a blank phone', () {
      expect(editProfilePhoneIssue(''), isNull);
      expect(editProfilePhoneIssue('  '), isNull);
    });

    test('accepts a local mobile', () {
      expect(editProfilePhoneIssue('01012345678'), isNull);
    });

    test('accepts a canonical +20 mobile', () {
      expect(editProfilePhoneIssue('+201012345678'), isNull);
    });

    test('rejects an invalid phone', () {
      expect(
        editProfilePhoneIssue('01312345678'),
        EditProfileFieldIssue.invalidPhone,
      );
    });
  });

  group('address line', () {
    test('accepts a blank address line', () {
      expect(editProfileAddressLineIssue(''), isNull);
      expect(editProfileAddressLineIssue('   '), isNull);
    });

    test('rejects an address line over the maximum length', () {
      expect(
        editProfileAddressLineIssue(
          'a' * (UpdateProfile.addressLineMaxLength + 1),
        ),
        EditProfileFieldIssue.tooLong,
      );
    });
  });

  group('city', () {
    test('accepts a blank city', () {
      expect(editProfileCityIssue(''), isNull);
    });

    test('rejects a city over the maximum length', () {
      expect(
        editProfileCityIssue('c' * (UpdateProfile.cityMaxLength + 1)),
        EditProfileFieldIssue.tooLong,
      );
    });
  });

  group('area', () {
    test('accepts a blank area', () {
      expect(editProfileAreaIssue(''), isNull);
    });

    test('rejects an area over the maximum length', () {
      expect(
        editProfileAreaIssue('a' * (UpdateProfile.areaMaxLength + 1)),
        EditProfileFieldIssue.tooLong,
      );
    });
  });
}
