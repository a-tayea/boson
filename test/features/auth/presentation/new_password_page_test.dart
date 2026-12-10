import 'dart:async';

import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/core/theme/boson_theme.dart';
import 'package:boson/features/auth/domain/entities/app_user.dart';
import 'package:boson/features/auth/domain/entities/auth_change.dart';
import 'package:boson/features/auth/domain/repositories/auth_repository.dart';
import 'package:boson/features/auth/domain/use_cases/auth_use_cases.dart';
import 'package:boson/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:boson/features/auth/presentation/pages/new_password_page.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

const _alice = AppUser(id: 'alice', email: 'alice@example.com');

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
    when(() => repository.updatePassword(password: any(named: 'password')))
        .thenAnswer((_) async => const Err(ValidationFailure()));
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

  Future<void> pumpPage(WidgetTester tester) {
    return tester.pumpWidget(
      BlocProvider.value(
        value: bloc,
        child: MaterialApp(
          theme: bosonTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const NewPasswordPage(),
        ),
      ),
    );
  }

  /// The bloc handles the stream and the tap on a later task.
  Future<void> settleAuth(WidgetTester tester) async {
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
    });
    await tester.pump();
  }

  Future<void> openRecovery(WidgetTester tester) async {
    await pumpPage(tester);
    changes.add(
      const AuthChangeRecovery(_alice, attempt: 1, isLatestAttempt: true),
    );
    await settleAuth(tester);
  }

  Future<void> submitPassword(WidgetTester tester) async {
    await tester.enterText(find.byType(TextFormField).at(0), 'password1');
    await tester.enterText(find.byType(TextFormField).at(1), 'password1');
    await tester.tap(find.byType(FilledButton));
    await settleAuth(tester);
  }

  testWidgets('a rejected password stays on the form without retry', (
    tester,
  ) async {
    await openRecovery(tester);
    await submitPassword(tester);

    expect(
      find.text('That password was not accepted. Choose a different one.'),
      findsOneWidget,
    );
    expect(find.text('Retry'), findsNothing);
    expect(find.text('Update password'), findsOneWidget);
  });

  testWidgets('a network failure can be retried', (tester) async {
    when(() => repository.updatePassword(password: any(named: 'password')))
        .thenAnswer((_) async => const Err(NetworkFailure()));

    await openRecovery(tester);
    await submitPassword(tester);

    expect(
      find.text('Could not complete the request. Try again.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Retry'));
    await settleAuth(tester);

    verify(() => repository.updatePassword(password: 'password1')).called(2);
  });
}
