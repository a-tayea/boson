import 'dart:async';

import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/auth/domain/entities/app_user.dart';
import 'package:boson/features/auth/domain/entities/auth_change.dart';
import 'package:boson/features/auth/domain/repositories/auth_repository.dart';
import 'package:boson/features/auth/domain/use_cases/auth_use_cases.dart';
import 'package:boson/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:boson/features/auth/presentation/bloc/auth_event.dart';
import 'package:boson/features/auth/presentation/bloc/auth_state.dart';
import 'package:boson/features/auth/presentation/sign_out_reset.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _FakeUserScopeCubit extends Cubit<int> {
  _FakeUserScopeCubit() : super(0);

  void reset() => emit(state + 1);
}

const _password = 'pw-12345678';
const _alice = AppUser(id: 'alice', email: 'alice@example.com');

void main() {
  group('latch', () {
    int resetsFor(List<AuthState> states) {
      var hadSession = false;
      var resets = 0;
      for (final state in states) {
        final step = applySessionReset(hadSession: hadSession, current: state);
        hadSession = step.hadSession;
        if (step.shouldReset) {
          resets += 1;
        }
      }
      return resets;
    }

    test('startup unauthenticated does not reset', () {
      expect(resetsFor(const [Unauthenticated()]), 0);
    });

    test('loading then unauthenticated without a session does not reset', () {
      expect(resetsFor(const [AuthLoading(), Unauthenticated()]), 0);
    });

    test('a session cleared after loading resets once', () {
      expect(
        resetsFor(const [
          Authenticated(_alice),
          AuthLoading(),
          Unauthenticated(),
          Unauthenticated(),
        ]),
        1,
      );
    });

    test('a failed password update stays in recovery and does not reset', () {
      expect(
        resetsFor(const [
          PasswordRecovery(_alice),
          PasswordRecovery(_alice, failure: NetworkFailure()),
        ]),
        0,
      );
    });
  });

  group('listener', () {
    late _MockAuthRepository repository;
    late StreamController<AuthChange> changes;
    late AppUser? currentUser;
    late _FakeUserScopeCubit scope;
    late AuthBloc bloc;

    setUp(() {
      repository = _MockAuthRepository();
      currentUser = null;
      scope = _FakeUserScopeCubit();
      changes = StreamController<AuthChange>.broadcast();
      when(repository.watchAuthChanges).thenAnswer((_) => changes.stream);
      when(repository.getCurrentUser).thenAnswer((_) => Ok(currentUser));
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
      await scope.close();
    });

    /// A frame must already be scheduled. Pumping flushes bloc events queued
    /// on this test's clock.
    Future<void> deliver(WidgetTester tester) async {
      await tester.pump();
      await tester.pump();
    }

    /// The session stream listens from [setUp], outside this test's clock.
    /// [runAsync] runs the event on the real clock, where that listener lives.
    Future<void> send(WidgetTester tester, AuthChange change) {
      return tester
          .runAsync(() async {
            changes.add(change);
            await Future<void>.delayed(Duration.zero);
            await Future<void>.delayed(Duration.zero);
            await Future<void>.delayed(Duration.zero);
          })
          .then((_) {});
    }

    Future<void> showListener(WidgetTester tester) {
      return tester.pumpWidget(
        BlocProvider.value(
          value: bloc,
          child: SignOutResetListener(
            onSignedOut: scope.reset,
            child: const SizedBox.shrink(),
          ),
        ),
      );
    }

    Future<List<AuthState>> signOut(WidgetTester tester) {
      return tester
          .runAsync(() async {
            final emitted = <AuthState>[];
            final subscription = bloc.stream.listen(emitted.add);
            bloc.add(const SignOutRequested());
            await Future<void>.delayed(Duration.zero);
            await Future<void>.delayed(Duration.zero);
            await Future<void>.delayed(Duration.zero);
            await subscription.cancel();
            return emitted;
          })
          .then((emitted) => emitted ?? <AuthState>[]);
    }

    testWidgets('a null startup snapshot does not reset', (tester) async {
      await showListener(tester);
      await send(tester, const AuthChangeInitial(null));
      await tester.pump();

      expect(bloc.state, const Unauthenticated());
      expect(scope.state, 0);
    });

    testWidgets('a timeout with no user does not reset', (tester) async {
      await showListener(tester);
      bloc.add(const BootstrapTimedOut());
      await deliver(tester);

      expect(bloc.state, const Unauthenticated());
      expect(scope.state, 0);
    });

    testWidgets('sign-out success from a held session resets once', (
      tester,
    ) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await send(tester, const AuthChangeSignedIn(_alice));
      expect(bloc.state, const Authenticated(_alice));
      await showListener(tester);

      final emitted = await signOut(tester);

      expect(emitted, const [Unauthenticated()]);
      expect(scope.state, 1);
    });

    testWidgets('sign-out failure from a held session resets once', (
      tester,
    ) async {
      when(repository.signOut)
          .thenAnswer((_) async => const Err(NetworkFailure()));
      await tester.pumpWidget(const SizedBox.shrink());
      await send(tester, const AuthChangeSignedIn(_alice));
      await showListener(tester);

      final emitted = await signOut(tester);

      expect(emitted, const [Unauthenticated()]);
      expect(scope.state, 1);
    });

    testWidgets('sign-out success from recovery resets once', (tester) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await send(
        tester,
        const AuthChangeRecovery(_alice, attempt: 1, isLatestAttempt: true),
      );
      expect(bloc.state, const PasswordRecovery(_alice));
      await showListener(tester);

      final emitted = await signOut(tester);

      expect(emitted, const [Unauthenticated()]);
      expect(scope.state, 1);
    });

    testWidgets('sign-out failure from recovery resets once', (tester) async {
      when(repository.signOut)
          .thenAnswer((_) async => const Err(NetworkFailure()));
      await tester.pumpWidget(const SizedBox.shrink());
      await send(
        tester,
        const AuthChangeRecovery(_alice, attempt: 1, isLatestAttempt: true),
      );
      await showListener(tester);

      final emitted = await signOut(tester);

      expect(emitted, const [Unauthenticated()]);
      expect(scope.state, 1);
    });

    testWidgets('a failed sign-in that keeps the session does not reset', (
      tester,
    ) async {
      currentUser = _alice;
      await tester.pumpWidget(const SizedBox.shrink());
      await send(tester, const AuthChangeSignedIn(_alice));
      await showListener(tester);
      when(() => repository.signIn(email: _alice.email, password: _password))
          .thenAnswer((_) async => const Err(AuthFailure()));

      final emitted = await tester.runAsync(() async {
        final recorded = <AuthState>[];
        final subscription = bloc.stream.listen(recorded.add);
        bloc.add(
          const SignInRequested(
            email: 'alice@example.com',
            password: _password,
          ),
        );
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);
        await subscription.cancel();
        return recorded;
      });
      await tester.pump();

      expect(emitted, const [AuthLoading(), Authenticated(_alice)]);
      expect(scope.state, 0);
      verifyNever(repository.signOut);
    });
  });
}
