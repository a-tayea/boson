import 'dart:async';

import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/auth/domain/entities/app_user.dart';
import 'package:boson/features/auth/domain/entities/auth_change.dart';
import 'package:boson/features/auth/domain/entities/sign_up_outcome.dart';
import 'package:boson/features/auth/domain/repositories/auth_repository.dart';
import 'package:boson/features/auth/domain/use_cases/auth_use_cases.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const user = AppUser(id: 'user-1', email: 'ada@example.com');
  const signInResult = Ok<AppUser>(user);
  const signUpResult = Ok<SignUpOutcome>(SignUpSession(user));
  const voidResult = Ok<void>(null);
  const resetResult = Ok<int>(4);
  const updateResult = Ok<AppUser>(user);
  const currentUserResult = Ok<AppUser?>(user);

  group('SignIn', () {
    test('forwards email and password', () async {
      final repository = _FakeAuthRepository(signInResult: signInResult);

      final actual = await SignIn(repository)
          .call(email: 'ada@example.com', password: 'pw-12345678');

      expect(actual, same(signInResult));
      expect(repository.signInEmail, 'ada@example.com');
      expect(repository.signInPassword, 'pw-12345678');
    });
  });

  group('SignUp', () {
    test('forwards email and password', () async {
      final repository = _FakeAuthRepository(signUpResult: signUpResult);

      final actual = await SignUp(repository)
          .call(email: 'ada@example.com', password: 'pw-12345678');

      expect(actual, same(signUpResult));
      expect(repository.signUpEmail, 'ada@example.com');
      expect(repository.signUpPassword, 'pw-12345678');
    });
  });

  group('SignOut', () {
    test('forwards the call', () async {
      final repository = _FakeAuthRepository(signOutResult: voidResult);

      final actual = await SignOut(repository).call();

      expect(actual, same(voidResult));
      expect(repository.signOutCount, 1);
    });
  });

  group('CaptureSignOutFence', () {
    test('returns the repository fence', () {
      final repository = _FakeAuthRepository(fence: 4);

      final actual = CaptureSignOutFence(repository).call();

      expect(actual, 4);
      expect(repository.fenceCount, 1);
    });
  });

  group('DiscardRecoveryAttempt', () {
    test('forwards the attempt', () {
      final repository = _FakeAuthRepository();

      DiscardRecoveryAttempt(repository).call(3);

      expect(repository.discardedAttempt, 3);
    });
  });

  group('SignOutRecoveryIfCurrent', () {
    test('forwards the attempt and returns the repository result', () async {
      final repository = _FakeAuthRepository();

      final actual = await SignOutRecoveryIfCurrent(repository).call(3);

      expect(actual, const Ok<bool>(true));
      expect(repository.recoverySignOutAttempt, 3);
    });
  });

  group('ResetPassword', () {
    test('forwards the email and returns the attempt', () async {
      final repository = _FakeAuthRepository(resetResult: resetResult);

      final actual = await ResetPassword(repository)
          .call(email: 'ada@example.com');

      expect(actual, same(resetResult));
      expect(repository.resetEmail, 'ada@example.com');
    });
  });

  group('UpdatePassword', () {
    test('forwards the password', () async {
      final repository = _FakeAuthRepository(updateResult: updateResult);

      final actual = await UpdatePassword(repository)
          .call(password: 'pw-12345678');

      expect(actual, same(updateResult));
      expect(repository.updatePasswordValue, 'pw-12345678');
    });
  });

  group('GetCurrentUser', () {
    test('returns the repository result', () {
      final repository = _FakeAuthRepository(
        currentUserResult: currentUserResult,
      );

      final actual = GetCurrentUser(repository).call();

      expect(actual, same(currentUserResult));
      expect(repository.currentUserCount, 1);
    });
  });

  group('WatchAuthChanges', () {
    test('returns the repository stream', () async {
      final repository = _FakeAuthRepository();
      const change = AuthChangeSignedOut();

      final stream = WatchAuthChanges(repository).call();
      repository.changes.add(change);

      await expectLater(stream, emits(change));
      await repository.changes.close();
    });
  });
}

final class _FakeAuthRepository implements AuthRepository {
  _FakeAuthRepository({
    this.signInResult = const Err(AuthFailure()),
    this.signUpResult = const Err(AuthFailure()),
    this.signOutResult = const Ok<void>(null),
    this.resetResult = const Ok<int>(1),
    this.fence = 0,
    this.updateResult = const Err(AuthFailure()),
    this.currentUserResult = const Ok<AppUser?>(null),
  });

  final Result<AppUser> signInResult;
  String? signInEmail;
  String? signInPassword;

  final Result<SignUpOutcome> signUpResult;
  String? signUpEmail;
  String? signUpPassword;

  final Result<void> signOutResult;
  var signOutCount = 0;

  final int fence;
  var fenceCount = 0;

  final Result<int> resetResult;
  String? resetEmail;

  final Result<AppUser> updateResult;
  String? updatePasswordValue;

  final Result<AppUser?> currentUserResult;
  var currentUserCount = 0;
  final changes = StreamController<AuthChange>();

  @override
  Stream<AuthChange> watchAuthChanges() => changes.stream;

  @override
  Future<Result<AppUser>> signIn({
    required String email,
    required String password,
  }) async {
    signInEmail = email;
    signInPassword = password;
    return signInResult;
  }

  @override
  Future<Result<SignUpOutcome>> signUp({
    required String email,
    required String password,
  }) async {
    signUpEmail = email;
    signUpPassword = password;
    return signUpResult;
  }

  @override
  Future<Result<void>> signOut() async {
    signOutCount += 1;
    return signOutResult;
  }

  @override
  int captureSignOutFence() {
    fenceCount += 1;
    return fence;
  }

  var discardedAttempt = 0;
  var recoverySignOutAttempt = 0;

  @override
  void discardRecoveryAttempt(int attempt) {
    discardedAttempt = attempt;
  }

  @override
  Future<Result<bool>> signOutRecoveryIfCurrent(int attempt) async {
    recoverySignOutAttempt = attempt;
    return const Ok(true);
  }

  @override
  Future<Result<int>> resetPassword({required String email}) async {
    resetEmail = email;
    return resetResult;
  }

  @override
  Future<Result<AppUser>> updatePassword({required String password}) async {
    updatePasswordValue = password;
    return updateResult;
  }

  @override
  Result<AppUser?> getCurrentUser() {
    currentUserCount += 1;
    return currentUserResult;
  }
}
