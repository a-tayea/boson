import 'dart:async';

import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/failure_mapper.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/auth/data/datasources/auth_remote_data_source.dart';
import 'package:boson/features/auth/data/recovery_attempt_store.dart';
import 'package:boson/features/auth/domain/entities/app_user.dart';
import 'package:boson/features/auth/domain/entities/auth_change.dart';
import 'package:boson/features/auth/domain/entities/sign_up_outcome.dart';
import 'package:boson/features/auth/domain/repositories/auth_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Maps GoTrue sessions and exceptions into [Result].
final class SupabaseAuthRepository implements AuthRepository {
  /// [dataSource] performs the SDK calls.
  ///
  /// [attempts] is the verifier store passed to Supabase at startup. The SDK
  /// writes it during a reset, and recovery events are stamped from it.
  SupabaseAuthRepository(this._dataSource, this._attempts);

  final AuthRemoteDataSource _dataSource;
  final RecoveryAttemptStore _attempts;

  @override
  Future<Result<AppUser>> signIn({
    required String email,
    required String password,
  }) {
    return _run(() async {
      final response = await _dataSource.signInWithPassword(
        email: email,
        password: password,
      );
      final session = response.session;
      if (session == null) {
        return const Err(AuthFailure());
      }
      return _mapUser(session.user);
    });
  }

  @override
  Future<Result<SignUpOutcome>> signUp({
    required String email,
    required String password,
  }) {
    return _run(() async {
      final response = await _dataSource.signUp(
        email: email,
        password: password,
      );
      final session = response.session;
      if (session != null) {
        return switch (_mapUser(session.user)) {
          Ok(:final value) => Ok(SignUpSession(value)),
          Err(:final failure) => Err(failure),
        };
      }
      if (response.user != null) {
        return const Ok(SignUpConfirmationPending());
      }
      return const Err(UnexpectedFailure());
    });
  }

  @override
  Future<Result<void>> signOut() {
    return _run(() async {
      await _dataSource.signOut();
      return const Ok(null);
    });
  }

  @override
  int captureSignOutFence() => _attempts.captureSignOutFence();

  @override
  void discardRecoveryAttempt(int attempt) {
    _attempts.discardRecovery(attempt);
  }

  @override
  Future<Result<bool>> signOutRecoveryIfCurrent(int attempt) {
    // No await before sign-out. GoTrue removes the current session in the
    // synchronous prefix of signOut, before this method returns a future.
    final session = _attempts.sessionFor(attempt);
    final isCurrent =
        session != null && identical(_dataSource.currentSession, session);
    _attempts.discardRecovery(attempt);
    if (!isCurrent) {
      return Future<Result<bool>>.value(const Ok(false));
    }
    final pending = _dataSource.signOut();
    return _run(() async {
      await pending;
      return const Ok(true);
    });
  }

  @override
  Future<Result<int>> resetPassword({required String email}) {
    return _run(() async {
      await _dataSource.resetPasswordForEmail(email: email);
      final attempt = _attempts.issuedAttempt;
      if (attempt == 0) {
        return const Err(UnexpectedFailure());
      }
      return Ok(attempt);
    });
  }

  @override
  Future<Result<AppUser>> updatePassword({required String password}) {
    return _run(() async {
      try {
        final response = await _dataSource.updatePassword(password: password);
        final user = response.user;
        if (user == null) {
          return const Err(UnexpectedFailure());
        }
        return _mapUser(user);
      } on AuthException catch (error) {
        // Policy rejections leave the recovery session in place. Every other
        // auth error is still mapped by [_run], including a missing session.
        if (_isPasswordPolicyRejection(error)) {
          return const Err(ValidationFailure());
        }
        rethrow;
      }
    });
  }

  @override
  Result<AppUser?> getCurrentUser() {
    try {
      final session = _dataSource.currentSession;
      if (session == null) {
        return const Ok(null);
      }
      return switch (_mapUser(session.user)) {
        Ok(:final value) => Ok(value),
        Err(:final failure) => Err(failure),
      };
    } on Object catch (error) {
      // Programming errors propagate. SDK and transport errors become
      // a Failure.
      return Err(mapException(error));
    }
  }

  @override
  Stream<AuthChange> watchAuthChanges() {
    return _dataSource.authStateChanges.expand((authState) {
      final change = _mapChange(authState);
      if (change == null) {
        return const Iterable<AuthChange>.empty();
      }
      return <AuthChange>[change];
    });
  }

  Future<Result<T>> _run<T>(Future<Result<T>> Function() action) async {
    try {
      return await action();
    } on Object catch (error) {
      // Programming errors propagate. SDK and transport errors become
      // a Failure.
      return Err(mapException(error));
    }
  }

  /// True when GoTrue refused the password and kept the session.
  ///
  /// [AuthWeakPasswordException] is thrown only for `weak_password`.
  /// [ErrorCode.samePassword] is the other `PUT /user` code for a password
  /// the user can change. `validation_failed` is a generic parameter error
  /// and stays an auth failure.
  bool _isPasswordPolicyRejection(AuthException error) {
    if (error is AuthWeakPasswordException) {
      return true;
    }
    return error is AuthApiException &&
        error.code == ErrorCode.samePassword.code;
  }

  /// Reads id and email off a GoTrue user.
  ///
  /// Blank means empty or whitespace. This checks the response, not the
  /// submitted password or email.
  Result<AppUser> _mapUser(User user) {
    final id = user.id.trim();
    final email = user.email?.trim();
    if (id.isEmpty || email == null || email.isEmpty) {
      return const Err(UnexpectedFailure());
    }
    return Ok(AppUser(id: id, email: email));
  }

  /// Maps one auth-client event. A blank session user is omitted.
  ///
  /// [AuthChangeEvent.initialSession] with no session is a signed-out
  /// snapshot, not a blank user.
  AuthChange? _mapChange(AuthState authState) {
    final session = authState.session;
    final user = session == null ? null : _sessionUser(session.user);
    return switch (authState.event) {
      AuthChangeEvent.initialSession =>
        session == null ? const AuthChangeInitial(null) : _initialOrDrop(user),
      AuthChangeEvent.signedIn ||
      AuthChangeEvent.mfaChallengeVerified => _signedInOrDrop(user),
      AuthChangeEvent.passwordRecovery => _recoveryOrDrop(user, session),
      AuthChangeEvent.tokenRefreshed => _refreshedOrDrop(user),
      AuthChangeEvent.userUpdated => _userUpdatedOrDrop(user),
      AuthChangeEvent.signedOut => const AuthChangeSignedOut(),
      // The SDK still lists this unused event. It means the session ended.
      // ignore: deprecated_member_use
      AuthChangeEvent.userDeleted => const AuthChangeSignedOut(),
    };
  }

  AppUser? _sessionUser(User user) {
    return switch (_mapUser(user)) {
      Ok(:final value) => value,
      Err() => null,
    };
  }

  AuthChange? _initialOrDrop(AppUser? user) {
    if (user == null) {
      return null;
    }
    return AuthChangeInitial(user);
  }

  AuthChange? _signedInOrDrop(AppUser? user) {
    if (user == null) {
      return null;
    }
    return AuthChangeSignedIn(user);
  }

  AuthChange? _recoveryOrDrop(AppUser? user, Session? session) {
    if (session == null) {
      return null;
    }
    // The binding stays until the bloc accepts or rejects. A user that cannot
    // be mapped never reaches the bloc, so this call decides immediately.
    final stamp = _attempts.stampFor(session);
    if (user == null) {
      if (stamp != null) {
        unawaited(signOutRecoveryIfCurrent(stamp.attempt));
      }
      return null;
    }
    return AuthChangeRecovery(
      user,
      attempt: stamp?.attempt,
      isLatestAttempt: stamp?.isLatestAttempt ?? false,
    );
  }

  AuthChange? _refreshedOrDrop(AppUser? user) {
    if (user == null) {
      return null;
    }
    return AuthChangeRefreshed(user);
  }

  AuthChange? _userUpdatedOrDrop(AppUser? user) {
    if (user == null) {
      return null;
    }
    return AuthChangeUserUpdated(user);
  }
}
