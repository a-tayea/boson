import 'dart:async';
import 'dart:io';

import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/auth/data/auth_redirect_url.dart';
import 'package:boson/features/auth/data/datasources/auth_remote_data_source.dart';
import 'package:boson/features/auth/data/recovery_attempt_store.dart';
import 'package:boson/features/auth/data/repositories/supabase_auth_repository.dart';
import 'package:boson/features/auth/domain/entities/app_user.dart';
import 'package:boson/features/auth/domain/entities/auth_change.dart';
import 'package:boson/features/auth/domain/entities/sign_up_outcome.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  const user = AppUser(id: 'user-1', email: 'ada@example.com');

  group('authRedirectUrl', () {
    test('matches the allow-listed login callback', () {
      expect(authRedirectUrl, 'io.github.atayea.boson://login-callback');
    });
  });

  group('SupabaseAuthRepository', () {
    late _FakeAuthRemoteDataSource source;
    late RecoveryAttemptStore attempts;
    late SupabaseAuthRepository repository;

    setUp(() {
      source = _FakeAuthRemoteDataSource();
      attempts = RecoveryAttemptStore(_MemoryStorage());
      source.onReset = () {
        return attempts.setItem(
          key: RecoveryAttemptStore.verifierKey,
          value: 'verifier/passwordRecovery',
        );
      };
      repository = SupabaseAuthRepository(source, attempts);
    });

    // close() does not finish until a listener attaches. These tests often
    // never listen, so waiting on it would time the test out.
    tearDown(() {
      source.states.close();
    });

    group('signIn', () {
      test('maps a session to the signed-in user', () async {
        source.signInResponse = AuthResponse(session: _session(_gotrueUser()));

        final result = await repository.signIn(
          email: 'ada@example.com',
          password: 'pw-12345678',
        );

        expect(result, isA<Ok<AppUser>>());
        expect((result as Ok<AppUser>).value, user);
      });

      test('forwards the submitted email and password unchanged', () async {
        source.signInResponse = AuthResponse(session: _session(_gotrueUser()));

        await repository.signIn(email: ' ada@example.com ', password: 'pw 1');

        expect(source.signInEmail, ' ada@example.com ');
        expect(source.signInPassword, 'pw 1');
      });

      test('maps an auth exception to an auth failure', () async {
        source.error = const AuthException('rejected');

        final result = await repository.signIn(
          email: 'ada@example.com',
          password: 'pw-12345678',
        );

        expect(result, isA<Err<AppUser>>());
        expect((result as Err<AppUser>).failure, isA<AuthFailure>());
      });

      test('maps a retryable auth fetch to a network failure', () async {
        source.error = AuthRetryableFetchException();

        final result = await repository.signIn(
          email: 'ada@example.com',
          password: 'pw-12345678',
        );

        expect(result, isA<Err<AppUser>>());
        expect((result as Err<AppUser>).failure, isA<NetworkFailure>());
      });

      test('maps a socket exception to a network failure', () async {
        source.error = const SocketException('failed');

        final result = await repository.signIn(
          email: 'ada@example.com',
          password: 'pw-12345678',
        );

        expect(result, isA<Err<AppUser>>());
        expect((result as Err<AppUser>).failure, isA<NetworkFailure>());
      });

      test('maps a sign-in without a session to an auth failure', () async {
        source.signInResponse = AuthResponse(user: _gotrueUser());

        final result = await repository.signIn(
          email: 'ada@example.com',
          password: 'pw-12345678',
        );

        expect(result, isA<Err<AppUser>>());
        expect((result as Err<AppUser>).failure, isA<AuthFailure>());
      });

      test(
        'maps a session with a null email to an unexpected failure',
        () async {
          source.signInResponse = AuthResponse(
            session: _session(_gotrueUser(email: null)),
          );

          final result = await repository.signIn(
            email: 'ada@example.com',
            password: 'pw-12345678',
          );

          expect(result, isA<Err<AppUser>>());
          expect((result as Err<AppUser>).failure, isA<UnexpectedFailure>());
        },
      );

      test('maps a blank email to an unexpected failure', () async {
        source.signInResponse = AuthResponse(
          session: _session(_gotrueUser(email: '   ')),
        );

        final result = await repository.signIn(
          email: 'ada@example.com',
          password: 'pw-12345678',
        );

        expect(result, isA<Err<AppUser>>());
        expect((result as Err<AppUser>).failure, isA<UnexpectedFailure>());
      });

      test('propagates a programming error', () {
        source.error = ArgumentError('bad argument');

        expect(
          () => repository.signIn(
            email: 'ada@example.com',
            password: 'pw-12345678',
          ),
          throwsArgumentError,
        );
      });
    });

    group('signUp', () {
      test('maps a session to a signed-up user', () async {
        source.signUpResponse = AuthResponse(session: _session(_gotrueUser()));

        final result = await repository.signUp(
          email: 'ada@example.com',
          password: 'pw-12345678',
        );

        expect(result, isA<Ok<SignUpOutcome>>());
        expect((result as Ok<SignUpOutcome>).value, const SignUpSession(user));
      });

      test(
        'maps a session with a null email to an unexpected failure',
        () async {
          source.signUpResponse = AuthResponse(
            session: _session(_gotrueUser(email: null)),
          );

          final result = await repository.signUp(
            email: 'ada@example.com',
            password: 'pw-12345678',
          );

          expect(result, isA<Err<SignUpOutcome>>());
          expect(
            (result as Err<SignUpOutcome>).failure,
            isA<UnexpectedFailure>(),
          );
        },
      );

      test('maps a user without a session to confirmation pending', () async {
        source.signUpResponse = AuthResponse(user: _gotrueUser(email: null));

        final result = await repository.signUp(
          email: 'ada@example.com',
          password: 'pw-12345678',
        );

        expect(result, isA<Ok<SignUpOutcome>>());
        expect(
          (result as Ok<SignUpOutcome>).value,
          const SignUpConfirmationPending(),
        );
      });

      test('maps no user and no session to an unexpected failure', () async {
        source.signUpResponse = AuthResponse();

        final result = await repository.signUp(
          email: 'ada@example.com',
          password: 'pw-12345678',
        );

        expect(result, isA<Err<SignUpOutcome>>());
        expect(
          (result as Err<SignUpOutcome>).failure,
          isA<UnexpectedFailure>(),
        );
      });
    });

    group('signOut', () {
      test('returns ok when sign-out succeeds', () async {
        final result = await repository.signOut();

        expect(result, isA<Ok<void>>());
        expect(source.signOutCount, 1);
      });

      test('maps a transport error to a network failure', () async {
        source.error = const SocketException('failed');

        final result = await repository.signOut();

        expect(result, isA<Err<void>>());
        expect((result as Err<void>).failure, isA<NetworkFailure>());
      });
    });

    group('resetPassword', () {
      test('returns the attempt stored for that email', () async {
        final result = await repository.resetPassword(email: 'ada@example.com');

        expect(result, isA<Ok<int>>());
        expect((result as Ok<int>).value, 1);
        expect(source.resetEmail, 'ada@example.com');
      });

      test('a send that stored no verifier is unexpected', () async {
        source.onReset = null;

        final result = await repository.resetPassword(email: 'ada@example.com');

        expect(result, isA<Err<int>>());
        expect((result as Err<int>).failure, isA<UnexpectedFailure>());
      });

      test('maps a transport error to a network failure', () async {
        source.error = AuthRetryableFetchException();

        final result = await repository.resetPassword(email: 'ada@example.com');

        expect(result, isA<Err<int>>());
        expect((result as Err<int>).failure, isA<NetworkFailure>());
      });
    });

    group('updatePassword', () {
      test('maps the returned user', () async {
        source.updateResponse = UserResponse.fromJson({
          'id': 'user-1',
          'aud': 'authenticated',
          'email': 'ada@example.com',
          'created_at': '2026-01-01T00:00:00.000Z',
        });

        final result = await repository.updatePassword(password: 'pw-12345678');

        expect(result, isA<Ok<AppUser>>());
        expect((result as Ok<AppUser>).value, user);
      });

      test('maps a missing user to an unexpected failure', () async {
        source.updateResponse = UserResponse.fromJson(<String, dynamic>{});

        final result = await repository.updatePassword(password: 'pw-12345678');

        expect(result, isA<Err<AppUser>>());
        expect((result as Err<AppUser>).failure, isA<UnexpectedFailure>());
      });

      test('maps a missing session to an auth failure', () async {
        source.error = AuthSessionMissingException();

        final result = await repository.updatePassword(password: 'pw-12345678');

        expect(result, isA<Err<AppUser>>());
        expect((result as Err<AppUser>).failure, isA<AuthFailure>());
      });

      test('maps a weak password to a validation failure', () async {
        source.error = AuthWeakPasswordException(
          message: 'weak',
          statusCode: '422',
          reasons: const ['length'],
        );

        final result = await repository.updatePassword(password: 'pw-12345678');

        expect(result, isA<Err<AppUser>>());
        expect((result as Err<AppUser>).failure, isA<ValidationFailure>());
      });

      test('maps same_password to a validation failure', () async {
        source.error = const AuthApiException(
          'same',
          statusCode: '422',
          code: 'same_password',
        );

        final result = await repository.updatePassword(password: 'pw-12345678');

        expect(result, isA<Err<AppUser>>());
        expect((result as Err<AppUser>).failure, isA<ValidationFailure>());
      });

      test('maps an expired session to an auth failure', () async {
        source.error = const AuthApiException(
          'expired',
          statusCode: '401',
          code: 'session_expired',
        );

        final result = await repository.updatePassword(password: 'pw-12345678');

        expect(result, isA<Err<AppUser>>());
        expect((result as Err<AppUser>).failure, isA<AuthFailure>());
      });

      test('maps validation_failed to an auth failure', () async {
        source.error = const AuthApiException(
          'invalid',
          statusCode: '400',
          code: 'validation_failed',
        );

        final result = await repository.updatePassword(password: 'pw-12345678');

        expect(result, isA<Err<AppUser>>());
        expect((result as Err<AppUser>).failure, isA<AuthFailure>());
      });

      test('maps a retryable auth fetch to a network failure', () async {
        source.error = AuthRetryableFetchException();

        final result = await repository.updatePassword(password: 'pw-12345678');

        expect(result, isA<Err<AppUser>>());
        expect((result as Err<AppUser>).failure, isA<NetworkFailure>());
      });
    });

    group('getCurrentUser', () {
      test('returns no user when the session is absent', () {
        final result = repository.getCurrentUser();

        expect(result, isA<Ok<AppUser?>>());
        expect((result as Ok<AppUser?>).value, isNull);
      });

      test('returns the current user when a session is present', () {
        source.session = _session(_gotrueUser());

        final result = repository.getCurrentUser();

        expect(result, isA<Ok<AppUser?>>());
        expect((result as Ok<AppUser?>).value, user);
      });

      test('maps a session with a null email to an unexpected failure', () {
        source.session = _session(_gotrueUser(email: null));

        final result = repository.getCurrentUser();

        expect(result, isA<Err<AppUser?>>());
        expect((result as Err<AppUser?>).failure, isA<UnexpectedFailure>());
      });

      test('propagates a programming error', () {
        source.error = ArgumentError('bad argument');

        expect(repository.getCurrentUser, throwsArgumentError);
      });
    });

    group('watchAuthChanges', () {
      test('maps each GoTrue event', () async {
        final changes = repository.watchAuthChanges();
        final session = _session(_gotrueUser());

        source.states.add(AuthState(AuthChangeEvent.initialSession, session));
        source.states.add(AuthState(AuthChangeEvent.signedIn, session));
        source.states.add(AuthState(AuthChangeEvent.passwordRecovery, session));
        source.states.add(AuthState(AuthChangeEvent.tokenRefreshed, session));
        source.states.add(AuthState(AuthChangeEvent.userUpdated, session));
        source.states.add(const AuthState(AuthChangeEvent.signedOut, null));
        source.states.add(
          AuthState(AuthChangeEvent.mfaChallengeVerified, session),
        );
        // ignore: deprecated_member_use
        source.states.add(const AuthState(AuthChangeEvent.userDeleted, null));
        source.states.add(
          const AuthState(AuthChangeEvent.initialSession, null),
        );

        await expectLater(
          changes,
          emitsInOrder(<AuthChange>[
            const AuthChangeInitial(user),
            const AuthChangeSignedIn(user),
            const AuthChangeRecovery(
              user,
              attempt: null,
              isLatestAttempt: false,
            ),
            const AuthChangeRefreshed(user),
            const AuthChangeUserUpdated(user),
            const AuthChangeSignedOut(),
            const AuthChangeSignedIn(user),
            const AuthChangeSignedOut(),
            const AuthChangeInitial(null),
          ]),
        );
      });

      test('stamps each recovery with its own session', () async {
        final first = _session(_gotrueUser(), accessToken: 'token-a');
        final second = _session(_gotrueUser(), accessToken: 'token-b');
        await attempts.setItem(
          key: RecoveryAttemptStore.verifierKey,
          value: 'one/passwordRecovery',
        );
        await attempts.getItem(key: RecoveryAttemptStore.verifierKey);
        await attempts.setItem(
          key: RecoveryAttemptStore.verifierKey,
          value: 'two/passwordRecovery',
        );
        attempts.bindRecoverySession(first);
        await attempts.getItem(key: RecoveryAttemptStore.verifierKey);
        attempts.bindRecoverySession(second);

        final changes = repository.watchAuthChanges();
        source.states.add(AuthState(AuthChangeEvent.passwordRecovery, second));
        source.states.add(AuthState(AuthChangeEvent.passwordRecovery, first));

        await expectLater(
          changes,
          emitsInOrder(<AuthChange>[
            const AuthChangeRecovery(user, attempt: 2, isLatestAttempt: true),
            const AuthChangeRecovery(user, attempt: 1, isLatestAttempt: false),
          ]),
        );
        expect(attempts.sessionFor(2), same(second));
        expect(attempts.sessionFor(1), same(first));
      });

      test('drops a session whose user has a blank email', () async {
        final changes = repository.watchAuthChanges();
        source.states.add(
          AuthState(
            AuthChangeEvent.signedIn,
            _session(_gotrueUser(email: ' ')),
          ),
        );
        source.states.add(const AuthState(AuthChangeEvent.signedOut, null));

        await expectLater(changes, emits(const AuthChangeSignedOut()));
      });

      test('forwards a stream error without an auth change', () async {
        final changes = repository.watchAuthChanges();
        final error = AuthRetryableFetchException();
        source.states.addError(error);

        await expectLater(changes, emitsError(same(error)));
      });
    });

    group('signOutRecoveryIfCurrent', () {
      test('a sign-in that is already current is left in place', () async {
        final recovery = _session(_gotrueUser(), accessToken: 'recovery');
        final signIn = _session(_gotrueUser(), accessToken: 'sign-in');
        await _bindRecovery(attempts, recovery);
        source.session = signIn;

        final result = await repository.signOutRecoveryIfCurrent(1);

        expect(
          result,
          isA<Ok<bool>>().having((ok) => ok.value, 'value', false),
        );
        expect(source.signOutCount, 0);
        expect(source.session, same(signIn));
        expect(attempts.sessionFor(1), isNull);
      });

      test(
        'sign-out removes the recovery session before a sign-in can replace it',
        () async {
          final recovery = _session(_gotrueUser(), accessToken: 'recovery');
          final signIn = _session(_gotrueUser(), accessToken: 'sign-in');
          await _bindRecovery(attempts, recovery);
          source.session = recovery;
          source.signOutGate = Completer<void>();

          final pending = repository.signOutRecoveryIfCurrent(1);

          expect(source.signedOutToken, 'recovery');
          expect(source.session, isNull);
          source.session = signIn;
          source.signOutGate!.complete();
          final result = await pending;

          expect(
            result,
            isA<Ok<bool>>().having((ok) => ok.value, 'value', true),
          );
          expect(source.signOutCount, 1);
          expect(source.session, same(signIn));
          expect(attempts.sessionFor(1), isNull);
        },
      );
    });
  });
}

Future<void> _bindRecovery(
  RecoveryAttemptStore attempts,
  Session session,
) async {
  await attempts.setItem(
    key: RecoveryAttemptStore.verifierKey,
    value: 'one/passwordRecovery',
  );
  await attempts.getItem(key: RecoveryAttemptStore.verifierKey);
  attempts.bindRecoverySession(session);
}

User _gotrueUser({String id = 'user-1', String? email = 'ada@example.com'}) {
  return User(
    id: id,
    appMetadata: const <String, dynamic>{},
    userMetadata: null,
    aud: 'authenticated',
    email: email,
    createdAt: '2026-01-01T00:00:00.000Z',
  );
}

Session _session(User user, {String accessToken = 'access-token'}) {
  return Session(accessToken: accessToken, tokenType: 'bearer', user: user);
}

final class _MemoryStorage extends GotrueAsyncStorage {
  final Map<String, String> values = {};

  @override
  Future<String?> getItem({required String key}) async => values[key];

  @override
  Future<void> removeItem({required String key}) async {
    values.remove(key);
  }

  @override
  Future<void> setItem({required String key, required String value}) async {
    values[key] = value;
  }
}

final class _FakeAuthRemoteDataSource implements AuthRemoteDataSource {
  Object? error;
  AuthResponse signInResponse = AuthResponse();
  AuthResponse signUpResponse = AuthResponse();
  UserResponse updateResponse = UserResponse.fromJson(<String, dynamic>{});
  Session? session;
  final states = StreamController<AuthState>();
  var signOutCount = 0;
  Completer<void>? signOutGate;
  String? signedOutToken;
  Future<void> Function()? onReset;
  String? signInEmail;
  String? signInPassword;
  String? resetEmail;

  @override
  Future<AuthResponse> signInWithPassword({
    required String email,
    required String password,
  }) async {
    _throwIfSet();
    signInEmail = email;
    signInPassword = password;
    return signInResponse;
  }

  @override
  Future<AuthResponse> signUp({
    required String email,
    required String password,
  }) async {
    _throwIfSet();
    return signUpResponse;
  }

  @override
  Future<void> signOut() {
    _throwIfSet();
    signedOutToken = session?.accessToken;
    session = null;
    signOutCount += 1;
    final gate = signOutGate;
    if (gate == null) {
      return Future<void>.value();
    }
    return gate.future;
  }

  @override
  Future<void> resetPasswordForEmail({required String email}) async {
    _throwIfSet();
    resetEmail = email;
    await onReset?.call();
  }

  @override
  Future<UserResponse> updatePassword({required String password}) async {
    _throwIfSet();
    return updateResponse;
  }

  @override
  Session? get currentSession {
    _throwIfSet();
    return session;
  }

  @override
  Stream<AuthState> get authStateChanges => states.stream;

  void _throwIfSet() {
    final thrown = error;
    if (thrown != null) {
      throw thrown;
    }
  }
}
