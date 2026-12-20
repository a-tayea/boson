import 'dart:io';

import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/profile/data/datasources/profile_remote_data_source.dart';
import 'package:boson/features/profile/data/repositories/supabase_profile_repository.dart';
import 'package:boson/features/profile/domain/entities/profile.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _userId = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';

void main() {
  late _FakeProfileRemoteDataSource source;
  late SupabaseProfileRepository repository;

  setUp(() {
    source = _FakeProfileRemoteDataSource();
    repository = SupabaseProfileRepository(source);
  });

  group('getProfile', () {
    test('returns the parsed profile', () async {
      source.row = _profileRow();

      final result = await repository.getProfile();

      expect(result, isA<Ok<Profile>>());
      expect(
        (result as Ok<Profile>).value,
        const Profile(
          id: _userId,
          fullName: 'Ada',
          phone: '+201012345678',
          addressLine: '14 El Tahrir St',
          city: 'Giza',
          area: 'Dokki',
        ),
      );
    });

    test('treats null and blank optional fields as absent', () async {
      source.row = _profileRow(
        fullName: null,
        phone: '',
        addressLine: '  ',
        city: null,
        area: null,
      );

      final result = await repository.getProfile();

      expect(
        (result as Ok<Profile>).value,
        const Profile(
          id: _userId,
          fullName: null,
          phone: null,
          addressLine: null,
          city: null,
          area: null,
        ),
      );
    });

    test('a missing row is not found', () async {
      final result = await repository.getProfile();

      expect(result, isA<Err<Profile>>());
      expect((result as Err<Profile>).failure, isA<NotFoundFailure>());
    });

    test('maps a socket exception to a network failure', () async {
      source.error = const SocketException('failed');

      final result = await repository.getProfile();

      expect(result, isA<Err<Profile>>());
      expect((result as Err<Profile>).failure, isA<NetworkFailure>());
    });

    test('maps an auth exception to an auth failure', () async {
      source.error = const AuthException('missing session');

      final result = await repository.getProfile();

      expect(result, isA<Err<Profile>>());
      expect((result as Err<Profile>).failure, isA<AuthFailure>());
    });

    test('maps a postgrest exception to a server failure', () async {
      source.error = const PostgrestException(message: 'db error', code: '500');

      final result = await repository.getProfile();

      expect(result, isA<Err<Profile>>());
      expect((result as Err<Profile>).failure, isA<ServerFailure>());
    });

    test('maps a missing single row to not found', () async {
      source.error = const PostgrestException(
        message: 'no rows',
        code: 'PGRST116',
      );

      final result = await repository.getProfile();

      expect(result, isA<Err<Profile>>());
      expect((result as Err<Profile>).failure, isA<NotFoundFailure>());
    });

    test('maps a bad row to an unexpected failure', () async {
      source.row = _profileRow(id: 'not-a-uuid');

      final result = await repository.getProfile();

      expect(result, isA<Err<Profile>>());
      expect((result as Err<Profile>).failure, isA<UnexpectedFailure>());
    });

    test('programming errors propagate', () {
      source.error = ArgumentError('bug');

      expect(repository.getProfile(), throwsArgumentError);
    });
  });

  group('updateDelivery', () {
    test('forwards the delivery columns and parses the stored row', () async {
      source.row = _profileRow(area: null);

      final result = await repository.updateDelivery(
        phone: '+201012345678',
        addressLine: '14 El Tahrir St',
        city: 'Giza',
        area: null,
      );

      expect(source.phone, '+201012345678');
      expect(source.addressLine, '14 El Tahrir St');
      expect(source.city, 'Giza');
      expect(source.area, isNull);
      expect(source.updateCalls, 1);
      expect(source.payloadKeys, ['phone', 'address_line', 'city', 'area']);
      expect((result as Ok<Profile>).value.area, isNull);
    });

    test('stores a blank area as null', () async {
      source.row = _profileRow(area: null);

      await repository.updateDelivery(
        phone: '+201012345678',
        addressLine: '14 El Tahrir St',
        city: 'Giza',
        area: '   ',
      );

      expect(source.area, isNull);
    });

    test('maps a socket exception to a network failure', () async {
      source.error = const SocketException('failed');

      final result = await repository.updateDelivery(
        phone: '+201012345678',
        addressLine: '14 El Tahrir St',
        city: 'Giza',
        area: null,
      );

      expect(result, isA<Err<Profile>>());
      expect((result as Err<Profile>).failure, isA<NetworkFailure>());
    });

    test('programming errors propagate', () {
      source.error = ArgumentError('bug');

      expect(
        repository.updateDelivery(
          phone: '+201012345678',
          addressLine: '14 El Tahrir St',
          city: 'Giza',
          area: null,
        ),
        throwsArgumentError,
      );
    });
  });

  group('updateProfile', () {
    test('forwards full name and the delivery columns', () async {
      source.row = _profileRow(fullName: 'Ada Lovelace', area: null);

      final result = await repository.updateProfile(
        fullName: 'Ada Lovelace',
        phone: '+201012345678',
        addressLine: '14 El Tahrir St',
        city: 'Giza',
        area: null,
      );

      expect(source.fullName, 'Ada Lovelace');
      expect(source.phone, '+201012345678');
      expect(source.addressLine, '14 El Tahrir St');
      expect(source.city, 'Giza');
      expect(source.area, isNull);
      expect(source.profileCalls, 1);
      expect(source.updateCalls, 0);
      expect(source.payloadKeys, [
        'full_name',
        'phone',
        'address_line',
        'city',
        'area',
      ]);
      final saved = (result as Ok<Profile>).value;
      expect(saved.fullName, 'Ada Lovelace');
      expect(saved.area, isNull);
    });

    test('stores a blank name and area as null', () async {
      source.row = _profileRow(fullName: null, area: null);

      await repository.updateProfile(
        fullName: '   ',
        phone: '+201012345678',
        addressLine: '14 El Tahrir St',
        city: 'Giza',
        area: '   ',
      );

      expect(source.fullName, isNull);
      expect(source.area, isNull);
    });

    test('maps a socket exception to a network failure', () async {
      source.error = const SocketException('failed');

      final result = await repository.updateProfile(
        fullName: 'Ada',
        phone: '+201012345678',
        addressLine: '14 El Tahrir St',
        city: 'Giza',
        area: null,
      );

      expect(result, isA<Err<Profile>>());
      expect((result as Err<Profile>).failure, isA<NetworkFailure>());
    });

    test('programming errors propagate', () {
      source.error = ArgumentError('bug');

      expect(
        repository.updateProfile(
          fullName: 'Ada',
          phone: '+201012345678',
          addressLine: '14 El Tahrir St',
          city: 'Giza',
          area: null,
        ),
        throwsArgumentError,
      );
    });
  });
}

Map<String, dynamic> _profileRow({
  String id = _userId,
  Object? fullName = 'Ada',
  Object? phone = '+201012345678',
  Object? addressLine = '14 El Tahrir St',
  Object? city = 'Giza',
  Object? area = 'Dokki',
}) {
  return {
    'id': id,
    'full_name': fullName,
    'phone': phone,
    'address_line': addressLine,
    'city': city,
    'area': area,
  };
}

final class _FakeProfileRemoteDataSource implements ProfileRemoteDataSource {
  Map<String, dynamic>? row;
  Object? error;
  String? fullName;
  String? phone;
  String? addressLine;
  String? city;
  String? area;
  int updateCalls = 0;
  int profileCalls = 0;
  List<String> payloadKeys = const [];

  @override
  Future<Map<String, dynamic>?> fetchProfile() {
    _throwIfNeeded();
    return Future<Map<String, dynamic>?>.value(row);
  }

  @override
  Future<Map<String, dynamic>> updateDelivery({
    required String? phone,
    required String? addressLine,
    required String? city,
    required String? area,
  }) {
    _throwIfNeeded();
    updateCalls += 1;
    this.phone = phone;
    this.addressLine = addressLine;
    this.city = city;
    this.area = area;
    payloadKeys = const ['phone', 'address_line', 'city', 'area'];
    final stored = row;
    if (stored == null) {
      throw StateError('missing row');
    }
    return Future<Map<String, dynamic>>.value(stored);
  }

  @override
  Future<Map<String, dynamic>> updateProfile({
    required String? fullName,
    required String? phone,
    required String? addressLine,
    required String? city,
    required String? area,
  }) {
    _throwIfNeeded();
    profileCalls += 1;
    this.fullName = fullName;
    this.phone = phone;
    this.addressLine = addressLine;
    this.city = city;
    this.area = area;
    payloadKeys = const ['full_name', 'phone', 'address_line', 'city', 'area'];
    final stored = row;
    if (stored == null) {
      throw StateError('missing row');
    }
    return Future<Map<String, dynamic>>.value(stored);
  }

  void _throwIfNeeded() {
    final thrown = error;
    if (thrown != null) {
      throw thrown;
    }
  }
}
