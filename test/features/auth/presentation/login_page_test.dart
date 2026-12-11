import 'dart:async';

import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/core/theme/boson_theme.dart';
import 'package:boson/features/auth/domain/entities/app_user.dart';
import 'package:boson/features/auth/domain/entities/auth_change.dart';
import 'package:boson/features/auth/domain/repositories/auth_repository.dart';
import 'package:boson/features/auth/domain/use_cases/auth_use_cases.dart';
import 'package:boson/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:boson/features/auth/presentation/pages/login_page.dart';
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
    changes = StreamController<AuthChange>.broadcast();
    when(repository.watchAuthChanges).thenAnswer((_) => changes.stream);
    when(repository.getCurrentUser).thenReturn(const Ok(null));
    when(repository.signOut).thenAnswer((_) async => const Ok<void>(null));
    when(repository.captureSignOutFence).thenReturn(0);
    when(() => repository.discardRecoveryAttempt(any())).thenReturn(null);
    when(() => repository.signOutRecoveryIfCurrent(any()))
        .thenAnswer((_) async => const Ok(false));
    when(
      () => repository.signIn(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    ).thenAnswer((_) async => const Err(AuthFailure()));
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

  Future<void> pumpLogin(WidgetTester tester) {
    return tester.pumpWidget(
      BlocProvider.value(
        value: bloc,
        child: MaterialApp(
          theme: bosonTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const LoginPage(),
        ),
      ),
    );
  }

  Future<void> enterCredentials(
    WidgetTester tester, {
    required String email,
    required String password,
  }) async {
    await tester.enterText(find.byType(TextFormField).at(0), email);
    await tester.enterText(find.byType(TextFormField).at(1), password);
  }

  /// The bloc handles the tap on a later task. One pump draws that frame.
  Future<void> settleAuth(WidgetTester tester) async {
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
    });
    await tester.pump();
  }

  testWidgets('an invalid email does not sign in', (tester) async {
    await pumpLogin(tester);
    await enterCredentials(tester, email: 'not-an-email', password: 'secret');
    await tester.tap(find.byType(FilledButton));
    await tester.pump();

    expect(find.text('Enter a valid email address.'), findsOneWidget);
    verifyNever(
      () => repository.signIn(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    );
  });

  testWidgets('an empty password does not sign in', (tester) async {
    await pumpLogin(tester);
    await enterCredentials(tester, email: 'a@b.co', password: '');
    await tester.tap(find.byType(FilledButton));
    await tester.pump();

    expect(find.text('Password is required.'), findsOneWidget);
    verifyNever(
      () => repository.signIn(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    );
  });

  testWidgets('a short password is still submitted', (tester) async {
    await pumpLogin(tester);
    await enterCredentials(tester, email: 'a@b.co', password: 'short');
    await tester.tap(find.byType(FilledButton));
    await settleAuth(tester);

    verify(() => repository.signIn(email: 'a@b.co', password: 'short'))
        .called(1);
  });

  testWidgets(
    'a valid submit shows the signing-in label and then the rejection',
    (tester) async {
      final gate = Completer<Result<AppUser>>();
      when(
        () => repository.signIn(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenAnswer((_) => gate.future);

      await pumpLogin(tester);
      await enterCredentials(tester, email: 'a@b.co', password: 'secret');
      await tester.tap(find.byType(FilledButton));
      await settleAuth(tester);

      expect(find.text('Signing in…'), findsOneWidget);

      gate.complete(const Err(AuthFailure()));
      await settleAuth(tester);

      expect(
        find.text(
          'Incorrect email or password. Check your details and try again.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('a network failure can be retried', (tester) async {
    when(
      () => repository.signIn(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    ).thenAnswer((_) async => const Err(NetworkFailure()));

    await pumpLogin(tester);
    await enterCredentials(tester, email: 'a@b.co', password: 'secret');
    await tester.tap(find.byType(FilledButton));
    await settleAuth(tester);

    expect(
      find.text('Could not complete the request. Try again.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Retry'));
    await settleAuth(tester);

    verify(() => repository.signIn(email: 'a@b.co', password: 'secret'))
        .called(2);
  });
}
