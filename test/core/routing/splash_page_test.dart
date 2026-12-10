import 'dart:async';

import 'package:boson/core/error/result.dart';
import 'package:boson/core/routing/splash_page.dart';
import 'package:boson/core/theme/boson_theme.dart';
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
}
