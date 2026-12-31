import 'dart:async';

import 'package:boson/core/error/result.dart';
import 'package:boson/core/routing/app_router.dart';
import 'package:boson/core/routing/auth_router_refresh.dart';
import 'package:boson/core/routing/splash_hold.dart';
import 'package:boson/core/routing/splash_page.dart';
import 'package:boson/core/theme/boson_theme.dart';
import 'package:boson/core/widgets/boson_orbit.dart';
import 'package:boson/core/widgets/boson_wordmark.dart';
import 'package:boson/features/auth/domain/entities/app_user.dart';
import 'package:boson/features/auth/domain/entities/auth_change.dart';
import 'package:boson/features/auth/domain/repositories/auth_repository.dart';
import 'package:boson/features/auth/domain/use_cases/auth_use_cases.dart';
import 'package:boson/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:boson/features/auth/presentation/bloc/auth_state.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  late _MockAuthRepository repository;
  late StreamController<AuthChange> changes;
  late AuthBloc bloc;

  setUp(() {
    repository = _MockAuthRepository();
    changes = StreamController<AuthChange>();
    when(repository.watchAuthChanges).thenAnswer((_) => changes.stream);
    when(repository.getCurrentUser).thenReturn(const Ok(null));
    when(repository.signOut).thenAnswer((_) async => const Ok<void>(null));
    when(repository.captureSignOutFence).thenReturn(0);
    when(() => repository.discardRecoveryAttempt(any())).thenReturn(null);
    when(() => repository.signOutRecoveryIfCurrent(any()))
        .thenAnswer((_) async => const Ok(false));
    bloc = AuthBloc(
      signIn: SignIn(repository),
      signUp: SignUp(repository),
      signOut: SignOut(repository),
      captureSignOutFence: CaptureSignOutFence(repository),
      discardRecoveryAttempt: DiscardRecoveryAttempt(repository),
      signOutRecoveryIfCurrent: SignOutRecoveryIfCurrent(repository),
      updatePassword: UpdatePassword(repository),
      getCurrentUser: GetCurrentUser(repository),
      watchAuthChanges: WatchAuthChanges(repository),
    );
  });

  tearDown(() async {
    await bloc.close();
    await changes.close();
  });

  Future<void> pumpSplash(WidgetTester tester) {
    return tester.pumpWidget(
      BlocProvider.value(
        value: bloc,
        child: MaterialApp(
          theme: bosonTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const SplashPage(),
        ),
      ),
    );
  }

  testWidgets('the timeout reads the session after 3 seconds', (tester) async {
    await pumpSplash(tester);
    expect(find.text('Restoring session…'), findsOneWidget);
    expect(bloc.state, isA<AuthInitial>());

    await tester.pump(const Duration(seconds: 3));
    await tester.pump();

    expect(bloc.state, const Unauthenticated());
    verify(repository.getCurrentUser).called(1);
  });

  testWidgets('leaving before 3 seconds does not read the session', (
    tester,
  ) async {
    await pumpSplash(tester);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 3));

    expect(bloc.state, isA<AuthInitial>());
    verifyNever(repository.getCurrentUser);
  });

  Future<void> expectFullTurn(WidgetTester tester) async {
    final particle = find.byKey(BosonOrbit.particleKey);
    final middle = tester.getCenter(find.byType(BosonOrbit));
    final quarter = SplashPage.orbitPeriod ~/ 4;

    final start = tester.getCenter(particle) - middle;
    await tester.pump(quarter);
    final afterQuarter = tester.getCenter(particle) - middle;
    await tester.pump(quarter);
    final afterHalf = tester.getCenter(particle) - middle;
    await tester.pump(quarter * 2);
    final afterFull = tester.getCenter(particle) - middle;

    // Same distance from the middle all the way, clockwise.
    expect(afterQuarter.distance, moreOrLessEquals(start.distance));
    expect(
      afterQuarter,
      offsetMoreOrLessEquals(Offset(-start.dy, start.dx), epsilon: 0.5),
    );
    expect(afterHalf, offsetMoreOrLessEquals(-start, epsilon: 0.5));
    expect(afterFull, offsetMoreOrLessEquals(start, epsilon: 0.5));
  }

  testWidgets('the name and its orbit sit in the middle', (tester) async {
    await pumpSplash(tester);
    final middle = tester.getCenter(find.byType(SplashPage));

    expect(
      tester.getCenter(find.byType(BosonOrbit)),
      offsetMoreOrLessEquals(middle, epsilon: 1),
    );
    expect(
      tester.getCenter(find.byType(BosonWordmark)),
      offsetMoreOrLessEquals(middle, epsilon: 1),
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('the particle keeps turning around the name', (tester) async {
    await pumpSplash(tester);
    await expectFullTurn(tester);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('the particle still turns when animations are reduced', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpSplash(tester);
    await expectFullTurn(tester);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a restored session waits until the splash has been seen', (
    tester,
  ) async {
    final hold = SplashHold();
    final refresh = AuthRouterRefresh(bloc.stream);
    final router = buildAppRouter(
      refreshListenable: refresh,
      readAuthState: () =>
          const PasswordRecovery(AppUser(id: 'u1', email: 'a@example.com')),
      requestSignOut: () {},
      splashHold: hold,
    );
    addTearDown(() {
      router.dispose();
      refresh.dispose();
      hold.dispose();
    });
    String path() => router.routerDelegate.currentConfiguration.uri.path;

    await tester.pumpWidget(
      BlocProvider.value(
        value: bloc,
        child: MaterialApp.router(
          theme: bosonTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 1400));
    expect(path(), '/splash');
    expect(find.byType(SplashPage), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    expect(hold.isHolding, isFalse);
    expect(path(), '/reset/new');
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
