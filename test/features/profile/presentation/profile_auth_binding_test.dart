import 'dart:async';

import 'package:boson/core/error/result.dart';
import 'package:boson/features/auth/domain/entities/app_user.dart';
import 'package:boson/features/auth/domain/entities/auth_change.dart';
import 'package:boson/features/auth/domain/repositories/auth_repository.dart';
import 'package:boson/features/auth/domain/use_cases/auth_use_cases.dart';
import 'package:boson/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:boson/features/auth/presentation/bloc/auth_state.dart';
import 'package:boson/features/profile/domain/entities/profile.dart';
import 'package:boson/features/profile/domain/repositories/profile_repository.dart';
import 'package:boson/features/profile/domain/use_cases/profile_use_cases.dart';
import 'package:boson/features/profile/presentation/profile_auth_binding.dart';
import 'package:boson/features/profile/presentation/profile_cubit.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockProfileRepository extends Mock implements ProfileRepository {}

const _alice = AppUser(id: 'alice', email: 'alice@example.com');
const _renamed = AppUser(id: 'alice', email: 'alice+new@example.com');
const _profile = Profile(
  id: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
  fullName: null,
  phone: null,
  addressLine: null,
  city: null,
  area: null,
);

void main() {
  late _MockAuthRepository authRepository;
  late _MockProfileRepository profileRepository;
  late StreamController<AuthChange> changes;
  late AuthBloc authBloc;
  late ProfileCubit profileCubit;
  var loads = 0;

  setUp(() {
    authRepository = _MockAuthRepository();
    profileRepository = _MockProfileRepository();
    changes = StreamController<AuthChange>.broadcast();
    loads = 0;
    when(authRepository.watchAuthChanges).thenAnswer((_) => changes.stream);
    when(authRepository.getCurrentUser).thenAnswer((_) => const Ok(null));
    when(authRepository.signOut).thenAnswer((_) async => const Ok<void>(null));
    when(authRepository.captureSignOutFence).thenReturn(0);
    when(() => authRepository.discardRecoveryAttempt(any())).thenReturn(null);
    when(() => authRepository.signOutRecoveryIfCurrent(any()))
        .thenAnswer((_) async => const Ok(false));
    when(profileRepository.getProfile).thenAnswer((_) async {
      loads += 1;
      return const Ok(_profile);
    });
    authBloc = AuthBloc(
      signIn: SignIn(authRepository),
      signUp: SignUp(authRepository),
      signOut: SignOut(authRepository),
      captureSignOutFence: CaptureSignOutFence(authRepository),
      discardRecoveryAttempt: DiscardRecoveryAttempt(authRepository),
      signOutRecoveryIfCurrent: SignOutRecoveryIfCurrent(authRepository),
      updatePassword: UpdatePassword(authRepository),
      getCurrentUser: GetCurrentUser(authRepository),
      watchAuthChanges: WatchAuthChanges(authRepository),
    );
    profileCubit = ProfileCubit(
      getProfile: GetProfile(profileRepository),
      updateProfile: UpdateProfile(profileRepository),
    );
  });

  tearDown(() async {
    await profileCubit.close();
    await authBloc.close();
    await changes.close();
  });

  Future<void> send(WidgetTester tester, AuthChange change) {
    return tester.runAsync(() async {
      changes.add(change);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
    });
  }

  Future<void> show(WidgetTester tester) {
    return tester.pumpWidget(
      BlocProvider<AuthBloc>.value(
        value: authBloc,
        child: BlocProvider<ProfileCubit>.value(
          value: profileCubit,
          child: const ProfileAuthBinding(child: SizedBox.shrink()),
        ),
      ),
    );
  }

  testWidgets('a session that is already authenticated loads once', (
    tester,
  ) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await send(tester, const AuthChangeSignedIn(_alice));
    expect(authBloc.state, const Authenticated(_alice));

    await show(tester);
    await tester.pump();

    expect(loads, 1);
    await send(tester, const AuthChangeRefreshed(_alice));
    await tester.pump();
    expect(loads, 1);
  });

  testWidgets('entering authenticated loads once and a refresh does not', (
    tester,
  ) async {
    await show(tester);
    expect(loads, 0);

    await send(tester, const AuthChangeSignedIn(_alice));
    await tester.pump();
    expect(authBloc.state, const Authenticated(_alice));
    expect(loads, 1);

    await send(tester, const AuthChangeRefreshed(_alice));
    await tester.pump();
    expect(loads, 1);

    await send(tester, const AuthChangeUserUpdated(_renamed));
    await tester.pump();
    expect(authBloc.state, const Authenticated(_renamed));
    expect(loads, 1);
  });
}
