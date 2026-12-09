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

  group('ResetPassword', () {
    test('forwards the email', () async {
      final repository = _FakeAuthRepository(resetResult: voidResult);

      final actual = await ResetPassword(repository)
          .call(email: 'ada@example.com');

      expect(actual, same(voidResult));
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
    this.resetResult = const Ok<void>(null),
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

  final Result<void> resetResult;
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
  Future<Result<void>> resetPassword({required String email}) async {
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
