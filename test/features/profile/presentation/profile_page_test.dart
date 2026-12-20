import 'dart:async';

import 'package:boson/core/error/result.dart';
import 'package:boson/core/theme/boson_theme.dart';
import 'package:boson/features/auth/domain/entities/app_user.dart';
import 'package:boson/features/auth/domain/entities/auth_change.dart';
import 'package:boson/features/auth/domain/repositories/auth_repository.dart';
import 'package:boson/features/auth/domain/use_cases/auth_use_cases.dart';
import 'package:boson/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:boson/features/auth/presentation/bloc/auth_event.dart';
import 'package:boson/features/auth/presentation/bloc/auth_state.dart';
import 'package:boson/features/profile/domain/entities/profile.dart';
import 'package:boson/features/profile/domain/repositories/profile_repository.dart';
import 'package:boson/features/profile/domain/use_cases/profile_use_cases.dart';
import 'package:boson/features/profile/presentation/pages/profile_page.dart';
import 'package:boson/features/profile/presentation/profile_cubit.dart';
import 'package:boson/features/profile/presentation/profile_state.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockProfileRepository extends Mock implements ProfileRepository {}

const _user = AppUser(id: 'alice', email: 'alice@example.com');
const _profile = Profile(
  id: 'alice',
  fullName: 'Ada',
  phone: '+201012345678',
  addressLine: '14 El Tahrir St',
  city: 'Giza',
  area: 'Dokki',
);

void main() {
  late _MockAuthRepository authRepository;
  late _MockProfileRepository profileRepository;
  late StreamController<AuthChange> authChanges;
  late AuthBloc authBloc;
  late ProfileCubit profileCubit;

  setUp(() {
    authRepository = _MockAuthRepository();
    profileRepository = _MockProfileRepository();
    authChanges = StreamController<AuthChange>.broadcast();
    when(authRepository.watchAuthChanges).thenAnswer((_) => authChanges.stream);
    when(authRepository.getCurrentUser).thenAnswer((_) => const Ok(null));
    when(authRepository.signOut).thenAnswer((_) async => const Ok<void>(null));
    when(authRepository.captureSignOutFence).thenReturn(0);
    when(() => authRepository.discardRecoveryAttempt(any())).thenReturn(null);
    when(() => authRepository.signOutRecoveryIfCurrent(any()))
        .thenAnswer((_) async => const Ok(false));
    when(profileRepository.getProfile)
        .thenAnswer((_) async => const Ok(_profile));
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
    await authChanges.close();
  });

  Future<void> settleAuth(WidgetTester tester) {
    return tester.runAsync(() async {
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
    });
  }

  testWidgets('the Wishlist row is enabled and opens /wishlist', (
    tester,
  ) async {
    when(authRepository.getCurrentUser).thenAnswer((_) => const Ok(_user));
    authBloc.add(const BootstrapTimedOut());
    await settleAuth(tester);
    expect(authBloc.state, const Authenticated(_user));

    await tester.runAsync(profileCubit.load);
    expect(profileCubit.state, const ProfileLoaded(_profile));

    tester.view.physicalSize = const Size(400, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final router = GoRouter(
      initialLocation: '/profile',
      routes: [
        GoRoute(
          path: '/profile',
          builder: (context, state) => const ProfilePage(),
        ),
        GoRoute(
          path: '/wishlist',
          builder: (context, state) => const Text('Wishlist marker'),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      BlocProvider<AuthBloc>.value(
        value: authBloc,
        child: BlocProvider<ProfileCubit>.value(
          value: profileCubit,
          child: MaterialApp.router(
            theme: bosonTheme,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: router,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Wishlist'), findsOneWidget);
    expect(find.text('Saved products'), findsOneWidget);
    expect(find.text('Available later'), findsNothing);
    expect(find.bySemanticsLabel('Wishlist. Saved products'), findsOneWidget);

    await tester.tap(find.text('Wishlist'));
    await tester.pump();
    await tester.pump();

    expect(router.state.uri.path, '/wishlist');
    expect(find.text('Wishlist marker'), findsOneWidget);
  });
}
