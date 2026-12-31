import 'dart:async';

import 'package:boson/core/error/result.dart';
import 'package:boson/core/theme/boson_theme.dart';
import 'package:boson/features/auth/domain/entities/auth_change.dart';
import 'package:boson/features/auth/domain/entities/sign_up_outcome.dart';
import 'package:boson/features/auth/domain/repositories/auth_repository.dart';
import 'package:boson/features/auth/domain/use_cases/auth_use_cases.dart';
import 'package:boson/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:boson/features/auth/presentation/pages/register_page.dart';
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

  Future<void> settleAuth(WidgetTester tester) async {
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
    });
    await tester.pump();
  }

  testWidgets('back is disabled while sign-up is in flight', (tester) async {
    final gate = Completer<Result<SignUpOutcome>>();
    when(
      () => repository.signUp(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    ).thenAnswer((_) => gate.future);

    await tester.pumpWidget(
      BlocProvider.value(
        value: bloc,
        child: MaterialApp(
          theme: bosonTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const RegisterPage(),
        ),
      ),
    );
    await tester.enterText(find.byType(TextFormField).at(0), 'ada@example.com');
    await tester.enterText(find.byType(TextFormField).at(1), 'password1');
    await tester.enterText(find.byType(TextFormField).at(2), 'password1');
    final submit = find.widgetWithText(FilledButton, 'Create account');
    await tester.ensureVisible(submit);
    await tester.pump();
    await tester.tap(submit);
    await settleAuth(tester);

    final back = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.arrow_back),
    );
    expect(back.onPressed, isNull);

    gate.complete(const Ok(SignUpConfirmationPending()));
    await settleAuth(tester);
  });
}
