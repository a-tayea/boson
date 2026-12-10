import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/auth/domain/entities/app_user.dart';
import 'package:boson/features/auth/domain/entities/auth_change.dart';
import 'package:boson/features/auth/domain/entities/sign_up_outcome.dart';
import 'package:boson/features/auth/domain/repositories/auth_repository.dart';
import 'package:boson/features/auth/domain/use_cases/auth_use_cases.dart';
import 'package:boson/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:boson/features/auth/presentation/bloc/auth_event.dart';
import 'package:boson/features/auth/presentation/bloc/auth_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

const _password = 'pw-12345678';
const _alice = AppUser(id: 'alice', email: 'alice@example.com');
const _bob = AppUser(id: 'bob', email: 'bob@example.com');
const _renamed = AppUser(id: 'alice', email: 'alice+new@example.com');

void main() {
  late MockAuthRepository repository;
  late StreamController<AuthChange> changes;
  late AppUser? currentUser;

  setUp(() {
    repository = MockAuthRepository();
    changes = StreamController<AuthChange>();
    currentUser = null;
    when(repository.watchAuthChanges).thenAnswer((_) => changes.stream);
    when(repository.getCurrentUser).thenAnswer((_) => Ok(currentUser));
    when(repository.signOut).thenAnswer((_) async => const Ok<void>(null));
    when(repository.captureSignOutFence).thenReturn(0);
    when(() => repository.discardRecoveryAttempt(any())).thenReturn(null);
    when(() => repository.signOutRecoveryIfCurrent(any()))
        .thenAnswer((_) async => const Ok(false));
  });

  tearDown(() => changes.close());

  AuthBloc buildBloc() {
    return AuthBloc(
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
  }

  void stubSignIn(String email, Future<Result<AppUser>> Function() action) {
    when(() => repository.signIn(email: email, password: _password))
        .thenAnswer((_) => action());
  }

  void stubSignUp(
    String email,
    Future<Result<SignUpOutcome>> Function() action,
  ) {
    when(() => repository.signUp(email: email, password: _password))
        .thenAnswer((_) => action());
  }

  group('commands', () {
    blocTest<AuthBloc, AuthState>(
      'sign-in success emits loading then authenticated',
      build: buildBloc,
      setUp: () {
        stubSignIn('alice@example.com', () async => const Ok(_alice));
      },
      act: (bloc) => bloc.add(
        const SignInRequested(email: 'alice@example.com', password: _password),
      ),
      expect: () => const [AuthLoading(), Authenticated(_alice)],
    );

    blocTest<AuthBloc, AuthState>(
      'sign-in failure with no session emits loading then auth error',
      build: buildBloc,
      setUp: () {
        stubSignIn('alice@example.com', () async => const Err(AuthFailure()));
      },
      act: (bloc) => bloc.add(
        const SignInRequested(email: 'alice@example.com', password: _password),
      ),
      expect: () => const [AuthLoading(), AuthError(AuthFailure())],
      verify: (_) {
        verifyNever(repository.signOut);
      },
    );

    blocTest<AuthBloc, AuthState>(
      'sign-up with a session emits authenticated',
      build: buildBloc,
      setUp: () {
        stubSignUp(
          'alice@example.com',
          () async => const Ok(SignUpSession(_alice)),
        );
      },
      act: (bloc) => bloc.add(
        const SignUpRequested(email: 'alice@example.com', password: _password),
      ),
      expect: () => const [AuthLoading(), Authenticated(_alice)],
    );

    blocTest<AuthBloc, AuthState>(
      'sign-up without a session waits for a later signed-in event',
      build: buildBloc,
      setUp: () {
        stubSignUp(
          'alice@example.com',
          () async => const Ok(SignUpConfirmationPending()),
        );
      },
      act: (bloc) async {
        bloc.add(
          const SignUpRequested(
            email: 'alice@example.com',
            password: _password,
          ),
        );
        await _deliver();
        changes.add(const AuthChangeSignedIn(_alice));
        await _deliver();
      },
      expect: () => const [
        AuthLoading(),
        EmailConfirmationPending(),
        Authenticated(_alice),
      ],
    );

    blocTest<AuthBloc, AuthState>(
      'update password success leaves recovery',
      build: buildBloc,
      seed: () => const PasswordRecovery(_alice),
      setUp: () {
        when(() => repository.updatePassword(password: _password))
            .thenAnswer((_) async => const Ok(_alice));
      },
      act: (bloc) =>
          bloc.add(const UpdatePasswordRequested(password: _password)),
      expect: () => const [Authenticated(_alice)],
    );

    blocTest<AuthBloc, AuthState>(
      'user updated and token refresh stay in recovery',
      build: buildBloc,
      seed: () => const PasswordRecovery(_alice),
      act: (bloc) async {
        changes.add(const AuthChangeUserUpdated(_alice));
        changes.add(const AuthChangeRefreshed(_alice));
        changes.add(const AuthChangeUserUpdated(_renamed));
        await _deliver();
      },
      expect: () => const [PasswordRecovery(_renamed)],
    );

    blocTest<AuthBloc, AuthState>(
      'a network failure stays in recovery with the failure',
      build: buildBloc,
      seed: () => const PasswordRecovery(_alice),
      setUp: () {
        when(() => repository.updatePassword(password: _password))
            .thenAnswer((_) async => const Err(NetworkFailure()));
      },
      act: (bloc) =>
          bloc.add(const UpdatePasswordRequested(password: _password)),
      expect: () => const [PasswordRecovery(_alice, failure: NetworkFailure())],
    );

    blocTest<AuthBloc, AuthState>(
      'a missing recovery session signs out',
      build: buildBloc,
      seed: () => const PasswordRecovery(_alice),
      setUp: () {
        when(() => repository.updatePassword(password: _password))
            .thenAnswer((_) async => const Err(AuthFailure()));
      },
      act: (bloc) =>
          bloc.add(const UpdatePasswordRequested(password: _password)),
      expect: () => const [Unauthenticated()],
    );

    blocTest<AuthBloc, AuthState>(
      'sign-out from a normal session emits unauthenticated on success',
      build: buildBloc,
      seed: () => const Authenticated(_alice),
      act: (bloc) => bloc.add(const SignOutRequested()),
      expect: () => const [Unauthenticated()],
    );

    blocTest<AuthBloc, AuthState>(
      'sign-out from a normal session emits unauthenticated on failure',
      build: buildBloc,
      seed: () => const Authenticated(_alice),
      setUp: () {
        when(repository.signOut)
            .thenAnswer((_) async => const Err(NetworkFailure()));
      },
      act: (bloc) => bloc.add(const SignOutRequested()),
      expect: () => const [Unauthenticated()],
    );

    blocTest<AuthBloc, AuthState>(
      'sign-out from recovery emits unauthenticated on success',
      build: buildBloc,
      seed: () => const PasswordRecovery(_alice),
      act: (bloc) => bloc.add(const SignOutRequested()),
      expect: () => const [Unauthenticated()],
    );

    blocTest<AuthBloc, AuthState>(
      'sign-out from recovery emits unauthenticated on failure',
      build: buildBloc,
      seed: () => const PasswordRecovery(_alice),
      setUp: () {
        when(repository.signOut)
            .thenAnswer((_) async => const Err(NetworkFailure()));
      },
      act: (bloc) => bloc.add(const SignOutRequested()),
      expect: () => const [Unauthenticated()],
    );

    blocTest<AuthBloc, AuthState>(
      'a signed-out event during recovery leaves recovery',
      build: buildBloc,
      seed: () => const PasswordRecovery(_alice),
      act: (bloc) async {
        changes.add(const AuthChangeSignedOut());
        await _deliver();
      },
      expect: () => const [Unauthenticated()],
    );
  });

  group('startup snapshot', () {
    blocTest<AuthBloc, AuthState>(
      'a user snapshot from the initial state authenticates',
      build: buildBloc,
      act: (bloc) async {
        changes.add(const AuthChangeInitial(_alice));
        await _deliver();
      },
      expect: () => const [Authenticated(_alice)],
    );

    blocTest<AuthBloc, AuthState>(
      'a null snapshot from the initial state signs out',
      build: buildBloc,
      act: (bloc) async {
        changes.add(const AuthChangeInitial(null));
        await _deliver();
      },
      expect: () => const [Unauthenticated()],
    );

    blocTest<AuthBloc, AuthState>(
      'a live sign-in is not replaced by a delayed null snapshot',
      build: buildBloc,
      act: (bloc) async {
        changes.add(const AuthChangeSignedIn(_alice));
        changes.add(const AuthChangeInitial(null));
        await _deliver();
      },
      expect: () => const [Authenticated(_alice)],
    );

    blocTest<AuthBloc, AuthState>(
      'a null snapshot during sign-in does not replace the result',
      build: buildBloc,
      setUp: () {
        final release = Completer<void>();
        final finished = Completer<void>();
        stubSignIn('alice@example.com', () async {
          await release.future;
          finished.complete();
          return const Ok(_alice);
        });
        _releaseSignIn = release;
        _finished = finished;
      },
      act: (bloc) async {
        bloc.add(
          const SignInRequested(
            email: 'alice@example.com',
            password: _password,
          ),
        );
        await _deliver();
        changes.add(const AuthChangeInitial(null));
        await _deliver();
        _releaseSignIn.complete();
        await _finished.future;
        await _deliver();
      },
      expect: () => const [AuthLoading(), Authenticated(_alice)],
    );

    blocTest<AuthBloc, AuthState>(
      'bootstrap timeout with a user authenticates',
      build: buildBloc,
      setUp: () {
        currentUser = _alice;
      },
      act: (bloc) => bloc.add(const BootstrapTimedOut()),
      expect: () => const [Authenticated(_alice)],
    );

    blocTest<AuthBloc, AuthState>(
      'bootstrap timeout without a user signs out',
      build: buildBloc,
      act: (bloc) => bloc.add(const BootstrapTimedOut()),
      expect: () => const [Unauthenticated()],
    );

    blocTest<AuthBloc, AuthState>(
      'bootstrap timeout with a read failure signs out',
      build: buildBloc,
      setUp: () {
        when(repository.getCurrentUser).thenReturn(const Err(NetworkFailure()));
      },
      act: (bloc) => bloc.add(const BootstrapTimedOut()),
      expect: () => const [Unauthenticated()],
    );

    blocTest<AuthBloc, AuthState>(
      'bootstrap timeout does nothing during recovery',
      build: buildBloc,
      seed: () => const PasswordRecovery(_alice),
      act: (bloc) => bloc.add(const BootstrapTimedOut()),
      expect: () => const <AuthState>[],
    );

    blocTest<AuthBloc, AuthState>(
      'a user snapshot still authenticates after timeout signed out',
      build: buildBloc,
      act: (bloc) async {
        bloc.add(const BootstrapTimedOut());
        changes.add(const AuthChangeInitial(_alice));
        await _deliver();
      },
      expect: () => const [Unauthenticated(), Authenticated(_alice)],
    );

    blocTest<AuthBloc, AuthState>(
      'a null snapshot does not replace a timeout session',
      build: buildBloc,
      setUp: () {
        currentUser = _alice;
      },
      act: (bloc) async {
        bloc.add(const BootstrapTimedOut());
        changes.add(const AuthChangeInitial(null));
        await _deliver();
      },
      expect: () => const [Authenticated(_alice)],
    );

    blocTest<AuthBloc, AuthState>(
      'a user snapshot after sign-out does not authenticate',
      build: buildBloc,
      seed: () => const Authenticated(_alice),
      act: (bloc) async {
        bloc.add(const SignOutRequested());
        await _deliver();
        changes.add(const AuthChangeInitial(_alice));
        await _deliver();
      },
      expect: () => const [Unauthenticated()],
    );
  });

  group('session changes', () {
    blocTest<AuthBloc, AuthState>(
      'token refresh for the same user emits nothing',
      build: buildBloc,
      seed: () => const Authenticated(_alice),
      act: (bloc) async {
        changes.add(const AuthChangeRefreshed(_alice));
        await _deliver();
      },
      expect: () => const <AuthState>[],
    );

    blocTest<AuthBloc, AuthState>(
      'a changed email stays authenticated',
      build: buildBloc,
      seed: () => const Authenticated(_alice),
      act: (bloc) async {
        changes.add(const AuthChangeUserUpdated(_renamed));
        await _deliver();
      },
      expect: () => const [Authenticated(_renamed)],
    );

    blocTest<AuthBloc, AuthState>(
      'a newer sign-in after sign-out still authenticates',
      build: buildBloc,
      seed: () => const Authenticated(_alice),
      setUp: () {
        stubSignIn('bob@example.com', () async => const Ok(_bob));
      },
      act: (bloc) async {
        bloc.add(const SignOutRequested());
        await _deliver();
        bloc.add(
          const SignInRequested(email: 'bob@example.com', password: _password),
        );
        await _deliver();
      },
      expect: () => const [
        Unauthenticated(),
        AuthLoading(),
        Authenticated(_bob),
      ],
    );
  });

  group('overlapping commands', () {
    late Completer<void> releaseFirst;

    setUp(() {
      releaseFirst = Completer<void>();
    });

    blocTest<AuthBloc, AuthState>(
      'an older sign-in cannot authenticate over a newer sign-in',
      build: buildBloc,
      setUp: () {
        final secondCaptured = Completer<void>();
        var reads = 0;
        when(repository.getCurrentUser).thenAnswer((_) {
          reads += 1;
          if (reads == 2 && !secondCaptured.isCompleted) {
            secondCaptured.complete();
          }
          return const Ok<AppUser?>(null);
        });
        stubSignIn('alice@example.com', () async {
          await releaseFirst.future;
          changes.add(const AuthChangeSignedIn(_alice));
          await _deliver();
          return const Ok(_alice);
        });
        stubSignIn('bob@example.com', () async {
          changes.add(const AuthChangeSignedIn(_bob));
          await _deliver();
          _finished.complete();
          return const Ok(_bob);
        });
        _secondCaptured = secondCaptured;
        _finished = Completer<void>();
      },
      act: (bloc) async {
        bloc.add(
          const SignInRequested(
            email: 'alice@example.com',
            password: _password,
          ),
        );
        await _deliver();
        bloc.add(
          const SignInRequested(email: 'bob@example.com', password: _password),
        );
        await _secondCaptured.future;
        releaseFirst.complete();
        await _finished.future;
        await _deliver();
      },
      expect: () => const [AuthLoading(), Authenticated(_bob)],
      verify: (bloc) {
        expect(bloc.state, const Authenticated(_bob));
      },
    );

    blocTest<AuthBloc, AuthState>(
      'an older sign-in cannot authenticate over a newer sign-up',
      build: buildBloc,
      setUp: () {
        final secondCaptured = Completer<void>();
        var reads = 0;
        when(repository.getCurrentUser).thenAnswer((_) {
          reads += 1;
          if (reads == 2 && !secondCaptured.isCompleted) {
            secondCaptured.complete();
          }
          return const Ok<AppUser?>(null);
        });
        stubSignIn('alice@example.com', () async {
          await releaseFirst.future;
          changes.add(const AuthChangeSignedIn(_alice));
          await _deliver();
          return const Ok(_alice);
        });
        stubSignUp('bob@example.com', () async {
          changes.add(const AuthChangeSignedIn(_bob));
          await _deliver();
          _finished.complete();
          return const Ok(SignUpSession(_bob));
        });
        _secondCaptured = secondCaptured;
        _finished = Completer<void>();
      },
      act: (bloc) async {
        bloc.add(
          const SignInRequested(
            email: 'alice@example.com',
            password: _password,
          ),
        );
        await _deliver();
        bloc.add(
          const SignUpRequested(email: 'bob@example.com', password: _password),
        );
        await _secondCaptured.future;
        releaseFirst.complete();
        await _finished.future;
        await _deliver();
      },
      expect: () => const [AuthLoading(), Authenticated(_bob)],
      verify: (bloc) {
        expect(bloc.state, const Authenticated(_bob));
      },
    );

    blocTest<AuthBloc, AuthState>(
      'a sign-in that finishes after sign-out stays signed out',
      build: buildBloc,
      setUp: () {
        final signOuts = Completer<void>();
        var signOutCount = 0;
        when(repository.signOut).thenAnswer((_) async {
          signOutCount += 1;
          changes.add(const AuthChangeSignedOut());
          await _deliver();
          if (signOutCount == 2 && !signOuts.isCompleted) {
            signOuts.complete();
          }
          return const Ok<void>(null);
        });
        stubSignIn('alice@example.com', () async {
          await releaseFirst.future;
          currentUser = _alice;
          changes.add(const AuthChangeSignedIn(_alice));
          await _deliver();
          return const Ok(_alice);
        });
        _secondCaptured = signOuts;
      },
      act: (bloc) async {
        bloc.add(
          const SignInRequested(
            email: 'alice@example.com',
            password: _password,
          ),
        );
        await _deliver();
        bloc.add(const SignOutRequested());
        await _deliver();
        releaseFirst.complete();
        await _secondCaptured.future.timeout(const Duration(seconds: 2));
        await _deliver();
      },
      expect: () => const [AuthLoading(), Unauthenticated()],
      verify: (bloc) {
        expect(bloc.state, const Unauthenticated());
        verify(repository.signOut).called(2);
      },
    );

    blocTest<AuthBloc, AuthState>(
      'a failed sign-in does not sign out a session that was already there',
      build: buildBloc,
      seed: () => const Authenticated(_alice),
      setUp: () {
        currentUser = _alice;
        stubSignIn('alice@example.com', () async => const Err(AuthFailure()));
      },
      act: (bloc) => bloc.add(
        const SignInRequested(email: 'alice@example.com', password: _password),
      ),
      expect: () => const [AuthLoading(), Authenticated(_alice)],
      verify: (_) {
        verifyNever(repository.signOut);
      },
    );

    blocTest<AuthBloc, AuthState>(
      'a failed sign-in signs out only a session saved by the older call',
      build: buildBloc,
      setUp: () {
        final secondCaptured = Completer<void>();
        var reads = 0;
        when(repository.getCurrentUser).thenAnswer((_) {
          reads += 1;
          if (reads == 2 && !secondCaptured.isCompleted) {
            secondCaptured.complete();
          }
          return Ok(currentUser);
        });
        when(repository.signOut).thenAnswer((_) async {
          currentUser = null;
          changes.add(const AuthChangeSignedOut());
          await _deliver();
          if (!_finished.isCompleted) {
            _finished.complete();
          }
          return const Ok<void>(null);
        });
        stubSignIn('alice@example.com', () async {
          await releaseFirst.future;
          currentUser = _bob;
          changes.add(const AuthChangeSignedIn(_bob));
          await _deliver();
          return const Ok(_bob);
        });
        stubSignIn('bob@example.com', () async => const Err(AuthFailure()));
        _secondCaptured = secondCaptured;
        _finished = Completer<void>();
      },
      act: (bloc) async {
        bloc.add(
          const SignInRequested(
            email: 'alice@example.com',
            password: _password,
          ),
        );
        await _deliver();
        bloc.add(
          const SignInRequested(email: 'bob@example.com', password: _password),
        );
        await _secondCaptured.future;
        releaseFirst.complete();
        await _finished.future.timeout(const Duration(seconds: 2));
        await _deliver();
      },
      expect: () => const [
        AuthLoading(),
        Unauthenticated(),
        AuthError(AuthFailure()),
      ],
      verify: (bloc) {
        expect(bloc.state, const AuthError(AuthFailure()));
        verify(repository.signOut).called(1);
      },
    );

    blocTest<AuthBloc, AuthState>(
      'sign-outs do not overlap, and an older signed-out event is ignored',
      build: buildBloc,
      setUp: () {
        _maxSignOuts = 0;
        final entered = Completer<void>();
        var inFlight = 0;
        var calls = 0;
        when(repository.signOut).thenAnswer((_) async {
          calls += 1;
          inFlight += 1;
          if (inFlight > _maxSignOuts) {
            _maxSignOuts = inFlight;
          }
          if (calls == 1) {
            entered.complete();
            await releaseFirst.future;
          }
          changes.add(const AuthChangeSignedOut());
          await _deliver();
          inFlight -= 1;
          return const Ok<void>(null);
        });
        stubSignIn('bob@example.com', () async {
          changes.add(const AuthChangeSignedIn(_bob));
          await _deliver();
          _finished.complete();
          return const Ok(_bob);
        });
        _finished = Completer<void>();
        _secondCaptured = entered;
      },
      act: (bloc) async {
        bloc.add(const SignOutRequested());
        await _secondCaptured.future;
        bloc.add(const SignOutRequested());
        await _deliver();
        expect(_maxSignOuts, 1);
        bloc.add(
          const SignInRequested(email: 'bob@example.com', password: _password),
        );
        await _deliver();
        releaseFirst.complete();
        await _finished.future.timeout(const Duration(seconds: 2));
        await _deliver();
      },
      expect: () => const [AuthLoading(), Authenticated(_bob)],
      verify: (bloc) {
        expect(_maxSignOuts, 1);
        expect(bloc.state, const Authenticated(_bob));
      },
    );
  });

  group('password recovery', () {
    const currentRecovery = AuthChangeRecovery(
      _alice,
      attempt: 2,
      isLatestAttempt: true,
    );
    const staleRecovery = AuthChangeRecovery(
      _alice,
      attempt: 1,
      isLatestAttempt: false,
    );

    blocTest<AuthBloc, AuthState>(
      'a current recovery with no sign-out in progress opens the form',
      build: buildBloc,
      act: (bloc) async {
        changes.add(currentRecovery);
        await _deliver();
      },
      expect: () => const [PasswordRecovery(_alice)],
      verify: (_) {
        verifyNever(repository.signOut);
        verify(() => repository.discardRecoveryAttempt(2)).called(1);
        verifyNever(() => repository.signOutRecoveryIfCurrent(any()));
      },
    );

    blocTest<AuthBloc, AuthState>(
      'a recovery after sign-out stays signed out until a reset arms it',
      build: buildBloc,
      setUp: () {
        currentUser = _alice;
      },
      act: (bloc) async {
        bloc.add(const SignOutRequested());
        await _deliver();
        changes.add(currentRecovery);
        await _deliver();
      },
      expect: () => const [Unauthenticated()],
      verify: (_) {
        verify(repository.signOut).called(2);
      },
    );

    blocTest<AuthBloc, AuthState>(
      'the armed attempt opens the form after sign-out',
      build: buildBloc,
      act: (bloc) async {
        bloc.add(const SignOutRequested());
        await _deliver();
        bloc.add(const RecoveryLinkExpected(2));
        changes.add(currentRecovery);
        await _deliver();
      },
      expect: () => const [Unauthenticated(), PasswordRecovery(_alice)],
      verify: (_) {
        verify(repository.signOut).called(1);
      },
    );

    blocTest<AuthBloc, AuthState>(
      'sign-out after a reset disarms that attempt',
      build: buildBloc,
      setUp: () {
        currentUser = _alice;
        when(repository.captureSignOutFence).thenReturn(2);
      },
      act: (bloc) async {
        bloc.add(const RecoveryLinkExpected(2));
        bloc.add(const SignOutRequested());
        await _deliver();
        changes.add(currentRecovery);
        await _deliver();
      },
      expect: () => const [Unauthenticated()],
      verify: (_) {
        verify(repository.signOut).called(2);
      },
    );

    blocTest<AuthBloc, AuthState>(
      'a reset stored after the sign-out fence can still arm',
      build: buildBloc,
      setUp: () {
        when(repository.captureSignOutFence).thenReturn(2);
      },
      act: (bloc) async {
        bloc.add(const SignOutRequested());
        await _deliver();
        bloc.add(const RecoveryLinkExpected(3));
        changes.add(
          const AuthChangeRecovery(_alice, attempt: 3, isLatestAttempt: true),
        );
        await _deliver();
      },
      expect: () => const [Unauthenticated(), PasswordRecovery(_alice)],
      verify: (_) {
        verify(repository.signOut).called(1);
      },
    );

    blocTest<AuthBloc, AuthState>(
      'a stale recovery is not accepted after a newer reset re-arms',
      build: buildBloc,
      setUp: () {
        currentUser = _alice;
      },
      act: (bloc) async {
        bloc.add(const SignOutRequested());
        await _deliver();
        bloc.add(const RecoveryLinkExpected(2));
        changes.add(staleRecovery);
        await _deliver();
      },
      expect: () => const [Unauthenticated()],
      verify: (_) {
        verify(repository.signOut).called(2);
      },
    );

    blocTest<AuthBloc, AuthState>(
      'a stale recovery does not sign out a newer sign-in',
      build: buildBloc,
      setUp: () {
        currentUser = _alice;
        stubSignIn('alice@example.com', () async => const Ok(_alice));
      },
      act: (bloc) async {
        bloc.add(
          const SignInRequested(
            email: 'alice@example.com',
            password: _password,
          ),
        );
        await _deliver();
        changes.add(staleRecovery);
        await _deliver();
      },
      expect: () => const [AuthLoading(), Authenticated(_alice)],
      verify: (_) {
        verifyNever(repository.signOut);
        verify(() => repository.signOutRecoveryIfCurrent(1)).called(1);
      },
    );

    blocTest<AuthBloc, AuthState>(
      'a rejected recovery signs out when no newer session is current',
      build: buildBloc,
      setUp: () {
        currentUser = _alice;
        stubSignIn('alice@example.com', () async => const Ok(_alice));
        when(() => repository.signOutRecoveryIfCurrent(1)).thenAnswer((_) {
          currentUser = null;
          changes.add(const AuthChangeSignedOut());
          return Future<Result<bool>>.value(const Ok(true));
        });
      },
      act: (bloc) async {
        bloc.add(
          const SignInRequested(
            email: 'alice@example.com',
            password: _password,
          ),
        );
        await _deliver();
        changes.add(staleRecovery);
        await _deliver();
      },
      expect: () => const [
        AuthLoading(),
        Authenticated(_alice),
        Unauthenticated(),
      ],
      verify: (_) {
        verifyNever(repository.signOut);
        verify(() => repository.signOutRecoveryIfCurrent(1)).called(1);
      },
    );

    blocTest<AuthBloc, AuthState>(
      'a signed-out event keeps a sign-in session that is still current',
      build: buildBloc,
      setUp: () {
        currentUser = _alice;
        stubSignIn('alice@example.com', () async => const Ok(_alice));
      },
      act: (bloc) async {
        bloc.add(
          const SignInRequested(
            email: 'alice@example.com',
            password: _password,
          ),
        );
        await _deliver();
        changes.add(const AuthChangeSignedOut());
        await _deliver();
      },
      expect: () => const [AuthLoading(), Authenticated(_alice)],
      verify: (_) {
        verifyNever(repository.signOut);
      },
    );
  });
}

var _maxSignOuts = 0;
late Completer<void> _secondCaptured;
late Completer<void> _releaseSignIn;
late Completer<void> _finished;

/// Lets the auth stream deliver an event and the bloc handle it.
///
/// Three yields cover the stream microtask, the bloc event, and the handler.
Future<void> _deliver() async {
  await Future<void>.value();
  await Future<void>.value();
  await Future<void>.value();
}
