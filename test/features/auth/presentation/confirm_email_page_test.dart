import 'dart:async';

import 'package:boson/core/error/result.dart';
import 'package:boson/core/routing/app_router.dart';
import 'package:boson/core/routing/auth_router_refresh.dart';
import 'package:boson/core/theme/boson_theme.dart';
import 'package:boson/features/auth/domain/entities/auth_change.dart';
import 'package:boson/features/auth/domain/entities/sign_up_outcome.dart';
import 'package:boson/features/auth/domain/repositories/auth_repository.dart';
import 'package:boson/features/auth/domain/use_cases/auth_use_cases.dart';
import 'package:boson/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:boson/features/auth/presentation/bloc/auth_event.dart';
import 'package:boson/features/auth/presentation/bloc/auth_state.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  late _MockAuthRepository repository;
  late StreamController<AuthChange> changes;
  late AuthBloc bloc;
  late AuthRouterRefresh refresh;
  late GoRouter router;

  setUp(() {
    repository = _MockAuthRepository();
    changes = StreamController<AuthChange>.broadcast();
    when(repository.watchAuthChanges).thenAnswer((_) => changes.stream);
    when(repository.getCurrentUser).thenReturn(const Ok(null));
    when(repository.captureSignOutFence).thenReturn(0);
    when(() => repository.discardRecoveryAttempt(any())).thenReturn(null);
    when(() => repository.signOutRecoveryIfCurrent(any()))
        .thenAnswer((_) async => const Ok(false));
    when(
      () => repository.signUp(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    ).thenAnswer((_) async => const Ok(SignUpConfirmationPending()));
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
    refresh = AuthRouterRefresh(bloc.stream);
    router = buildAppRouter(
      checkHealth: () async => const Ok<void>(null),
      refreshListenable: refresh,
      readAuthState: () => bloc.state,
      requestSignOut: () => bloc.add(const SignOutRequested()),
    );
  });

  tearDown(() async {
    router.dispose();
    refresh.dispose();
    await bloc.close();
    await changes.close();
  });

  Future<void> pumpRouter(WidgetTester tester) {
    return tester.pumpWidget(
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
  }

  Future<void> flush(WidgetTester tester) {
    return tester
        .runAsync(() async {
          await Future<void>.delayed(Duration.zero);
          await Future<void>.delayed(Duration.zero);
          await Future<void>.delayed(Duration.zero);
        })
        .then((_) {});
  }

  testWidgets('return to sign in opens login after the session is cleared', (
    tester,
  ) async {
    final gate = Completer<Result<void>>();
    when(repository.signOut).thenAnswer((_) => gate.future);

    await pumpRouter(tester);
    bloc.add(const SignUpRequested(email: 'a@b.co', password: 'password1'));
    await flush(tester);
    await tester.pump();
    await tester.pump();

    expect(bloc.state, const EmailConfirmationPending());
    expect(router.routeInformationProvider.value.uri.path, '/confirm-email');

    await tester.tap(find.text('Return to sign in'));
    await tester.pump();

    expect(router.routeInformationProvider.value.uri.path, '/confirm-email');
    verify(repository.signOut).called(1);

    gate.complete(const Ok<void>(null));
    await flush(tester);
    await tester.pump();
    await tester.pump();

    expect(bloc.state, const Unauthenticated());
    expect(router.routeInformationProvider.value.uri.path, '/login');
  });
}
