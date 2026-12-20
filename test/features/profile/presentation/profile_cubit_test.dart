import 'dart:async';

import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/profile/domain/entities/profile.dart';
import 'package:boson/features/profile/domain/repositories/profile_repository.dart';
import 'package:boson/features/profile/domain/use_cases/profile_use_cases.dart';
import 'package:boson/features/profile/presentation/profile_cubit.dart';
import 'package:boson/features/profile/presentation/profile_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockProfileRepository extends Mock implements ProfileRepository {}

const _alice = Profile(
  id: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
  fullName: 'Ada',
  phone: '+201012345678',
  addressLine: '14 El Tahrir St',
  city: 'Giza',
  area: 'Dokki',
);

const _bob = Profile(
  id: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
  fullName: 'Bob',
  phone: '+201112345678',
  addressLine: '8 Nile St',
  city: 'Cairo',
  area: null,
);

const _saved = Profile(
  id: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
  fullName: 'Ada',
  phone: '+201112345678',
  addressLine: '8 Nile St',
  city: 'Cairo',
  area: null,
);

const _named = Profile(
  id: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
  fullName: 'Ada Lovelace',
  phone: '+201112345678',
  addressLine: '8 Nile St',
  city: 'Cairo',
  area: null,
);

const _partial = Profile(
  id: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
  fullName: 'Ada',
  phone: null,
  addressLine: null,
  city: null,
  area: null,
);

void main() {
  late _MockProfileRepository repository;
  late ProfileCubit cubit;

  setUp(() {
    repository = _MockProfileRepository();
    cubit = ProfileCubit(
      getProfile: GetProfile(repository),
      updateProfile: UpdateProfile(repository),
    );
  });

  tearDown(() async {
    await cubit.close();
  });

  void stubUpdate(Result<Profile> result) {
    when(
      () => repository.updateDelivery(
        phone: any(named: 'phone'),
        addressLine: any(named: 'addressLine'),
        city: any(named: 'city'),
        area: any(named: 'area'),
      ),
    ).thenAnswer((_) async => result);
  }

  void stubSaveProfile(Result<Profile> result) {
    when(
      () => repository.updateProfile(
        fullName: any(named: 'fullName'),
        phone: any(named: 'phone'),
        addressLine: any(named: 'addressLine'),
        city: any(named: 'city'),
        area: any(named: 'area'),
      ),
    ).thenAnswer((_) async => result);
  }

  test('a found profile ends loaded', () async {
    when(repository.getProfile).thenAnswer((_) async => const Ok(_alice));

    final states = expectLater(
      cubit.stream,
      emitsInOrder([const ProfileLoading(), const ProfileLoaded(_alice)]),
    );
    await cubit.load();
    await states;
  });

  test('a load failure stays a failure', () async {
    when(repository.getProfile)
        .thenAnswer((_) async => const Err(NetworkFailure()));

    final states = expectLater(
      cubit.stream,
      emitsInOrder([
        const ProfileLoading(),
        const ProfileLoadFailure(NetworkFailure()),
      ]),
    );
    await cubit.load();
    await states;
  });

  test('saveDelivery returns the stored profile', () async {
    when(repository.getProfile).thenAnswer((_) async => const Ok(_alice));
    stubUpdate(const Ok(_saved));
    await cubit.load();

    final result = await cubit.saveDelivery(
      phone: '01112345678',
      addressLine: '8 Nile St',
      city: 'Cairo',
    );

    expect(result, isA<Ok<Profile>>());
    expect((result as Ok<Profile>).value, _saved);
    expect(cubit.state, const ProfileLoaded(_saved));
    verify(
      () => repository.updateDelivery(
        phone: '+201112345678',
        addressLine: '8 Nile St',
        city: 'Cairo',
        area: null,
      ),
    ).called(1);
    verifyNever(
      () => repository.updateProfile(
        fullName: any(named: 'fullName'),
        phone: any(named: 'phone'),
        addressLine: any(named: 'addressLine'),
        city: any(named: 'city'),
        area: any(named: 'area'),
      ),
    );
  });

  test('saveProfile returns the stored profile', () async {
    when(repository.getProfile).thenAnswer((_) async => const Ok(_alice));
    stubSaveProfile(const Ok(_named));
    await cubit.load();

    final result = await cubit.saveProfile(
      fullName: '  Ada Lovelace  ',
      phone: '01112345678',
      addressLine: '8 Nile St',
      city: 'Cairo',
      area: null,
    );

    expect(result, isA<Ok<Profile>>());
    expect((result as Ok<Profile>).value, _named);
    expect(cubit.state, const ProfileLoaded(_named));
    verify(
      () => repository.updateProfile(
        fullName: 'Ada Lovelace',
        phone: '+201112345678',
        addressLine: '8 Nile St',
        city: 'Cairo',
        area: null,
      ),
    ).called(1);
    verifyNever(
      () => repository.updateDelivery(
        phone: any(named: 'phone'),
        addressLine: any(named: 'addressLine'),
        city: any(named: 'city'),
        area: any(named: 'area'),
      ),
    );
  });

  test('saveProfile allows a partial profile', () async {
    when(repository.getProfile).thenAnswer((_) async => const Ok(_alice));
    stubSaveProfile(const Ok(_partial));
    await cubit.load();

    final result = await cubit.saveProfile(
      fullName: 'Ada',
      phone: '  ',
      addressLine: '',
      city: '  ',
      area: null,
    );

    expect(result, isA<Ok<Profile>>());
    expect((result as Ok<Profile>).value, _partial);
    expect(cubit.state, const ProfileLoaded(_partial));
    verify(
      () => repository.updateProfile(
        fullName: 'Ada',
        phone: null,
        addressLine: null,
        city: null,
        area: null,
      ),
    ).called(1);
  });

  test('invalid profile fields do not write', () async {
    when(repository.getProfile).thenAnswer((_) async => const Ok(_alice));
    await cubit.load();

    final badPhone = await cubit.saveProfile(
      fullName: 'Ada',
      phone: '01312345678',
      addressLine: '8 Nile St',
      city: 'Cairo',
      area: null,
    );
    final longName = await cubit.saveProfile(
      fullName: 'n' * 101,
      phone: '01112345678',
      addressLine: '8 Nile St',
      city: 'Cairo',
      area: null,
    );

    expect((badPhone as Err<Profile>).failure, isA<ValidationFailure>());
    expect((longName as Err<Profile>).failure, isA<ValidationFailure>());
    expect(cubit.state, const ProfileLoaded(_alice));
    verifyNever(
      () => repository.updateProfile(
        fullName: any(named: 'fullName'),
        phone: any(named: 'phone'),
        addressLine: any(named: 'addressLine'),
        city: any(named: 'city'),
        area: any(named: 'area'),
      ),
    );
    verifyNever(
      () => repository.updateDelivery(
        phone: any(named: 'phone'),
        addressLine: any(named: 'addressLine'),
        city: any(named: 'city'),
        area: any(named: 'area'),
      ),
    );
  });

  test('invalid checkout fields do not write', () async {
    when(repository.getProfile).thenAnswer((_) async => const Ok(_alice));
    await cubit.load();

    final emptyPhone = await cubit.saveDelivery(
      phone: '  ',
      addressLine: '8 Nile St',
      city: 'Cairo',
    );
    final badPhone = await cubit.saveDelivery(
      phone: '01312345678',
      addressLine: '8 Nile St',
      city: 'Cairo',
    );
    final blankAddress = await cubit.saveDelivery(
      phone: '01112345678',
      addressLine: '  ',
      city: 'Cairo',
    );
    final blankCity = await cubit.saveDelivery(
      phone: '01112345678',
      addressLine: '8 Nile St',
      city: '',
    );

    expect((emptyPhone as Err<Profile>).failure, isA<ValidationFailure>());
    expect((badPhone as Err<Profile>).failure, isA<ValidationFailure>());
    expect((blankAddress as Err<Profile>).failure, isA<ValidationFailure>());
    expect((blankCity as Err<Profile>).failure, isA<ValidationFailure>());
    expect(cubit.state, const ProfileLoaded(_alice));
    verifyNever(
      () => repository.updateDelivery(
        phone: any(named: 'phone'),
        addressLine: any(named: 'addressLine'),
        city: any(named: 'city'),
        area: any(named: 'area'),
      ),
    );
  });

  test('a repository save failure is returned and kept on state', () async {
    when(repository.getProfile).thenAnswer((_) async => const Ok(_alice));
    stubUpdate(const Err(NetworkFailure()));
    await cubit.load();

    final result = await cubit.saveDelivery(
      phone: '01112345678',
      addressLine: '8 Nile St',
      city: 'Cairo',
    );

    expect((result as Err<Profile>).failure, isA<NetworkFailure>());
    expect(
      cubit.state,
      const ProfileSaveFailure(profile: _alice, failure: NetworkFailure()),
    );
  });

  test('reset returns to initial', () async {
    when(repository.getProfile).thenAnswer((_) async => const Ok(_alice));
    await cubit.load();

    cubit.reset();

    expect(cubit.state, const ProfileInitial());
  });

  test(
    'a load that finishes after reset does not restore the profile',
    () async {
      final gate = Completer<Result<Profile>>();
      when(repository.getProfile).thenAnswer((_) => gate.future);

      final load = cubit.load();
      await pumpEventQueue();
      expect(cubit.state, const ProfileLoading());

      cubit.reset();
      gate.complete(const Ok(_alice));
      await load;

      expect(cubit.state, const ProfileInitial());
    },
  );

  test('a load failure that finishes after reset does not emit', () async {
    final gate = Completer<Result<Profile>>();
    when(repository.getProfile).thenAnswer((_) => gate.future);

    final load = cubit.load();
    await pumpEventQueue();
    cubit.reset();
    gate.complete(const Err(NetworkFailure()));
    await load;

    expect(cubit.state, const ProfileInitial());
  });

  test(
    'a save that finishes after reset does not restore the profile',
    () async {
      when(repository.getProfile).thenAnswer((_) async => const Ok(_alice));
      final gate = Completer<Result<Profile>>();
      when(
        () => repository.updateDelivery(
          phone: any(named: 'phone'),
          addressLine: any(named: 'addressLine'),
          city: any(named: 'city'),
          area: any(named: 'area'),
        ),
      ).thenAnswer((_) => gate.future);
      await cubit.load();

      final save = cubit.saveDelivery(
        phone: '01112345678',
        addressLine: '8 Nile St',
        city: 'Cairo',
      );
      await pumpEventQueue();
      expect(cubit.state, const ProfileSaving(_alice));

      cubit.reset();
      gate.complete(const Ok(_saved));
      final result = await save;

      expect((result as Err<Profile>).failure, isA<AuthFailure>());
      expect(cubit.state, const ProfileInitial());
    },
  );

  test('a save failure that finishes after reset does not emit', () async {
    when(repository.getProfile).thenAnswer((_) async => const Ok(_alice));
    final gate = Completer<Result<Profile>>();
    when(
      () => repository.updateDelivery(
        phone: any(named: 'phone'),
        addressLine: any(named: 'addressLine'),
        city: any(named: 'city'),
        area: any(named: 'area'),
      ),
    ).thenAnswer((_) => gate.future);
    await cubit.load();

    final save = cubit.saveDelivery(
      phone: '01112345678',
      addressLine: '8 Nile St',
      city: 'Cairo',
    );
    await pumpEventQueue();
    cubit.reset();
    gate.complete(const Err(NetworkFailure()));
    final result = await save;

    expect((result as Err<Profile>).failure, isA<AuthFailure>());
    expect(cubit.state, const ProfileInitial());
  });

  test('a late save after reset does not overwrite the next session', () async {
    final loadGate = Completer<Result<Profile>>();
    final saveGate = Completer<Result<Profile>>();
    var loads = 0;
    when(repository.getProfile).thenAnswer((_) {
      loads += 1;
      if (loads == 1) {
        return Future<Result<Profile>>.value(const Ok(_alice));
      }
      return loadGate.future;
    });
    when(
      () => repository.updateDelivery(
        phone: any(named: 'phone'),
        addressLine: any(named: 'addressLine'),
        city: any(named: 'city'),
        area: any(named: 'area'),
      ),
    ).thenAnswer((_) => saveGate.future);
    await cubit.load();

    final save = cubit.saveDelivery(
      phone: '01112345678',
      addressLine: '8 Nile St',
      city: 'Cairo',
    );
    await pumpEventQueue();
    cubit.reset();

    final nextLoad = cubit.load();
    await pumpEventQueue();
    loadGate.complete(const Ok(_bob));
    await nextLoad;
    expect(cubit.state, const ProfileLoaded(_bob));

    saveGate.complete(const Ok(_saved));
    final result = await save;

    expect((result as Err<Profile>).failure, isA<AuthFailure>());
    expect(cubit.state, const ProfileLoaded(_bob));
  });

  test(
    'a profile save that finishes after reset does not restore the profile',
    () async {
      when(repository.getProfile).thenAnswer((_) async => const Ok(_alice));
      final gate = Completer<Result<Profile>>();
      when(
        () => repository.updateProfile(
          fullName: any(named: 'fullName'),
          phone: any(named: 'phone'),
          addressLine: any(named: 'addressLine'),
          city: any(named: 'city'),
          area: any(named: 'area'),
        ),
      ).thenAnswer((_) => gate.future);
      await cubit.load();

      final save = cubit.saveProfile(
        fullName: 'Ada Lovelace',
        phone: '01112345678',
        addressLine: '8 Nile St',
        city: 'Cairo',
        area: null,
      );
      await pumpEventQueue();
      expect(cubit.state, const ProfileSaving(_alice));

      cubit.reset();
      gate.complete(const Ok(_named));
      final result = await save;

      expect((result as Err<Profile>).failure, isA<AuthFailure>());
      expect(cubit.state, const ProfileInitial());
    },
  );

  test(
    'saveProfile during an in-flight saveDelivery returns that result',
    () async {
      when(repository.getProfile).thenAnswer((_) async => const Ok(_alice));
      final gate = Completer<Result<Profile>>();
      when(
        () => repository.updateDelivery(
          phone: any(named: 'phone'),
          addressLine: any(named: 'addressLine'),
          city: any(named: 'city'),
          area: any(named: 'area'),
        ),
      ).thenAnswer((_) => gate.future);
      await cubit.load();

      final delivery = cubit.saveDelivery(
        phone: '01112345678',
        addressLine: '8 Nile St',
        city: 'Cairo',
      );
      await pumpEventQueue();
      expect(cubit.state, const ProfileSaving(_alice));

      final profile = cubit.saveProfile(
        fullName: 'n' * 101,
        phone: '01312345678',
        addressLine: '',
        city: '',
        area: null,
      );
      expect(identical(profile, delivery), isTrue);

      gate.complete(const Ok(_saved));
      final deliveryResult = await delivery;
      final profileResult = await profile;

      expect((deliveryResult as Ok<Profile>).value, _saved);
      expect((profileResult as Ok<Profile>).value, _saved);
      expect(cubit.state, const ProfileLoaded(_saved));
      verify(
        () => repository.updateDelivery(
          phone: '+201112345678',
          addressLine: '8 Nile St',
          city: 'Cairo',
          area: null,
        ),
      ).called(1);
      verifyNever(
        () => repository.updateProfile(
          fullName: any(named: 'fullName'),
          phone: any(named: 'phone'),
          addressLine: any(named: 'addressLine'),
          city: any(named: 'city'),
          area: any(named: 'area'),
        ),
      );
    },
  );

  test(
    'saveDelivery during an in-flight saveProfile returns that result',
    () async {
      when(repository.getProfile).thenAnswer((_) async => const Ok(_alice));
      final gate = Completer<Result<Profile>>();
      when(
        () => repository.updateProfile(
          fullName: any(named: 'fullName'),
          phone: any(named: 'phone'),
          addressLine: any(named: 'addressLine'),
          city: any(named: 'city'),
          area: any(named: 'area'),
        ),
      ).thenAnswer((_) => gate.future);
      await cubit.load();

      final profile = cubit.saveProfile(
        fullName: 'Ada Lovelace',
        phone: '01112345678',
        addressLine: '8 Nile St',
        city: 'Cairo',
        area: null,
      );
      await pumpEventQueue();
      expect(cubit.state, const ProfileSaving(_alice));

      final delivery = cubit.saveDelivery(
        phone: '  ',
        addressLine: '',
        city: '',
      );
      expect(identical(delivery, profile), isTrue);

      gate.complete(const Ok(_named));
      final profileResult = await profile;
      final deliveryResult = await delivery;

      expect((profileResult as Ok<Profile>).value, _named);
      expect((deliveryResult as Ok<Profile>).value, _named);
      expect(cubit.state, const ProfileLoaded(_named));
      verify(
        () => repository.updateProfile(
          fullName: 'Ada Lovelace',
          phone: '+201112345678',
          addressLine: '8 Nile St',
          city: 'Cairo',
          area: null,
        ),
      ).called(1);
      verifyNever(
        () => repository.updateDelivery(
          phone: any(named: 'phone'),
          addressLine: any(named: 'addressLine'),
          city: any(named: 'city'),
          area: any(named: 'area'),
        ),
      );
    },
  );
}
