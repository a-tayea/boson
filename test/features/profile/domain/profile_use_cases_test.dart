import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/profile/domain/entities/profile.dart';
import 'package:boson/features/profile/domain/repositories/profile_repository.dart';
import 'package:boson/features/profile/domain/use_cases/profile_use_cases.dart';
import 'package:flutter_test/flutter_test.dart';

const _profile = Profile(
  id: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
  fullName: 'Ada',
  phone: '+201012345678',
  addressLine: '14 El Tahrir St',
  city: 'Giza',
  area: 'Dokki',
);

void main() {
  late _FakeProfileRepository repository;

  setUp(() {
    repository = _FakeProfileRepository();
  });

  test('GetProfile forwards to the repository', () async {
    final result = await GetProfile(repository)();

    expect(result, isA<Ok<Profile>>());
    expect((result as Ok<Profile>).value, _profile);
    expect(repository.getCalls, 1);
  });

  test('UpdateProfile normalizes a local phone', () async {
    final result = await UpdateProfile(repository)(
      phone: '010 1234 5678',
      addressLine: '14 El Tahrir St',
      city: 'Giza',
      area: 'Dokki',
    );

    expect(result, isA<Ok<Profile>>());
    expect(repository.phone, '+201012345678');
    expect(repository.addressLine, '14 El Tahrir St');
    expect(repository.city, 'Giza');
    expect(repository.area, 'Dokki');
  });

  test('UpdateProfile stores a blank area as null', () async {
    await UpdateProfile(repository)(
      phone: '+201012345678',
      addressLine: '14 El Tahrir St',
      city: 'Giza',
      area: '  ',
    );

    expect(repository.area, isNull);
  });

  test('UpdateProfile allows an empty phone', () async {
    final result = await UpdateProfile(repository)(
      phone: '  ',
      addressLine: '14 El Tahrir St',
      city: 'Giza',
      area: null,
    );

    expect(result, isA<Ok<Profile>>());
    expect(repository.phone, isNull);
    expect(repository.updateCalls, 1);
  });

  test('UpdateProfile rejects an invalid phone without writing', () async {
    final result = await UpdateProfile(repository)(
      phone: '01312345678',
      addressLine: '14 El Tahrir St',
      city: 'Giza',
      area: null,
    );

    expect(result, isA<Err<Profile>>());
    expect((result as Err<Profile>).failure, isA<ValidationFailure>());
    expect(repository.updateCalls, 0);
  });

  test(
    'UpdateProfile rejects an over-length address without writing',
    () async {
      final result = await UpdateProfile(repository)(
        phone: '+201012345678',
        addressLine: 'a' * 201,
        city: 'Giza',
        area: null,
      );

      expect(result, isA<Err<Profile>>());
      expect((result as Err<Profile>).failure, isA<ValidationFailure>());
      expect(repository.updateCalls, 0);
    },
  );

  test('UpdateProfile rejects an over-length city without writing', () async {
    final result = await UpdateProfile(repository)(
      phone: '+201012345678',
      addressLine: '14 El Tahrir St',
      city: 'c' * 101,
      area: null,
    );

    expect((result as Err<Profile>).failure, isA<ValidationFailure>());
    expect(repository.updateCalls, 0);
  });

  test('UpdateProfile rejects an over-length area without writing', () async {
    final result = await UpdateProfile(repository)(
      phone: '+201012345678',
      addressLine: '14 El Tahrir St',
      city: 'Giza',
      area: 'a' * 101,
    );

    expect((result as Err<Profile>).failure, isA<ValidationFailure>());
    expect(repository.updateCalls, 0);
  });

  test('UpdateProfile call does not write full name', () async {
    await UpdateProfile(repository)(
      phone: '+201012345678',
      addressLine: '14 El Tahrir St',
      city: 'Giza',
      area: 'Dokki',
    );

    expect(repository.updateCalls, 1);
    expect(repository.profileCalls, 0);
    expect(repository.fullName, isNull);
  });

  test('saveProfile stores a blank name as null', () async {
    final result = await UpdateProfile(repository).saveProfile(
      fullName: '  ',
      phone: '+201012345678',
      addressLine: '14 El Tahrir St',
      city: 'Giza',
      area: 'Dokki',
    );

    expect(result, isA<Ok<Profile>>());
    expect(repository.fullName, isNull);
    expect(repository.profileCalls, 1);
    expect(repository.updateCalls, 0);
  });

  test('saveProfile trims a name before writing', () async {
    await UpdateProfile(repository).saveProfile(
      fullName: '  Ada Lovelace  ',
      phone: '+201012345678',
      addressLine: '14 El Tahrir St',
      city: 'Giza',
      area: 'Dokki',
    );

    expect(repository.fullName, 'Ada Lovelace');
  });

  test('saveProfile rejects an over-length name without writing', () async {
    final result = await UpdateProfile(repository).saveProfile(
      fullName: 'n' * 101,
      phone: '+201012345678',
      addressLine: '14 El Tahrir St',
      city: 'Giza',
      area: null,
    );

    expect(result, isA<Err<Profile>>());
    expect((result as Err<Profile>).failure, isA<ValidationFailure>());
    expect(repository.profileCalls, 0);
    expect(repository.updateCalls, 0);
  });

  test('saveProfile allows an empty phone and empty address fields', () async {
    final result = await UpdateProfile(repository).saveProfile(
      fullName: 'Ada',
      phone: '  ',
      addressLine: '  ',
      city: '',
      area: null,
    );

    expect(result, isA<Ok<Profile>>());
    expect(repository.fullName, 'Ada');
    expect(repository.phone, isNull);
    expect(repository.addressLine, isNull);
    expect(repository.city, isNull);
    expect(repository.area, isNull);
    expect(repository.profileCalls, 1);
  });

  test('saveProfile rejects an invalid phone without writing', () async {
    final result = await UpdateProfile(repository).saveProfile(
      fullName: 'Ada',
      phone: '01312345678',
      addressLine: '14 El Tahrir St',
      city: 'Giza',
      area: null,
    );

    expect(result, isA<Err<Profile>>());
    expect((result as Err<Profile>).failure, isA<ValidationFailure>());
    expect(repository.profileCalls, 0);
  });

  test('saveProfile normalizes a local phone', () async {
    await UpdateProfile(repository).saveProfile(
      fullName: 'Ada',
      phone: '010 1234 5678',
      addressLine: '14 El Tahrir St',
      city: 'Giza',
      area: 'Dokki',
    );

    expect(repository.phone, '+201012345678');
    expect(repository.profileCalls, 1);
  });
}

final class _FakeProfileRepository implements ProfileRepository {
  int getCalls = 0;
  int updateCalls = 0;
  int profileCalls = 0;
  String? fullName;
  String? phone;
  String? addressLine;
  String? city;
  String? area;

  @override
  Future<Result<Profile>> getProfile() async {
    getCalls += 1;
    return const Ok(_profile);
  }

  @override
  Future<Result<Profile>> updateDelivery({
    required String? phone,
    required String? addressLine,
    required String? city,
    required String? area,
  }) async {
    updateCalls += 1;
    this.phone = phone;
    this.addressLine = addressLine;
    this.city = city;
    this.area = area;
    return const Ok(_profile);
  }

  @override
  Future<Result<Profile>> updateProfile({
    required String? fullName,
    required String? phone,
    required String? addressLine,
    required String? city,
    required String? area,
  }) async {
    profileCalls += 1;
    this.fullName = fullName;
    this.phone = phone;
    this.addressLine = addressLine;
    this.city = city;
    this.area = area;
    return const Ok(_profile);
  }
}
