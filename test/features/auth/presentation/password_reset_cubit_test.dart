import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/auth/domain/repositories/auth_repository.dart';
import 'package:boson/features/auth/domain/use_cases/auth_use_cases.dart';
import 'package:boson/features/auth/presentation/password_reset_cubit.dart';
import 'package:boson/features/auth/presentation/password_reset_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  late _MockAuthRepository repository;
  late PasswordResetCubit cubit;
  late List<int> accepted;

  setUp(() {
    repository = _MockAuthRepository();
    accepted = [];
    cubit = PasswordResetCubit(
      ResetPassword(repository),
      onAccepted: accepted.add,
    );
  });

  tearDown(() async {
    await cubit.close();
  });

  test('a sent email ends in the sent state', () async {
    when(() => repository.resetPassword(email: 'a@b.co'))
        .thenAnswer((_) async => const Ok<int>(3));

    await cubit.submit('a@b.co');

    expect(cubit.state, const PasswordResetSent());
    expect(accepted, [3]);
  });

  test('an auth rejection keeps the failure', () async {
    when(() => repository.resetPassword(email: 'a@b.co'))
        .thenAnswer((_) async => const Err(AuthFailure()));

    await cubit.submit('a@b.co');

    expect(cubit.state, const PasswordResetFailure(AuthFailure()));
    expect(accepted, isEmpty);
  });

  test('a network failure keeps the failure', () async {
    when(() => repository.resetPassword(email: 'a@b.co'))
        .thenAnswer((_) async => const Err(NetworkFailure()));

    await cubit.submit('a@b.co');

    expect(cubit.state, const PasswordResetFailure(NetworkFailure()));
    expect(accepted, isEmpty);
  });

  test('a second submit while one is in flight is ignored', () async {
    var calls = 0;
    when(() => repository.resetPassword(email: 'a@b.co')).thenAnswer((_) async {
      calls += 1;
      return const Ok<int>(3);
    });

    final first = cubit.submit('a@b.co');
    final second = cubit.submit('a@b.co');
    await Future.wait([first, second]);

    expect(calls, 1);
    expect(cubit.state, const PasswordResetSent());
  });
}
