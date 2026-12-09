import 'package:boson/core/error/failure.dart';
import 'package:boson/features/auth/domain/entities/app_user.dart';
import 'package:boson/features/auth/presentation/auth_merge_listen_when.dart';
import 'package:boson/features/auth/presentation/bloc/auth_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const user = AppUser(id: 'user-1', email: 'ada@example.com');
  const renamed = AppUser(id: 'user-1', email: 'ada+new@example.com');

  test('is true only when a non-authenticated state becomes authenticated', () {
    const authenticated = Authenticated(user);

    expect(
      shouldMergeGuestCartOnAuth(
        previous: const AuthLoading(),
        current: authenticated,
      ),
      isTrue,
    );
    expect(
      shouldMergeGuestCartOnAuth(
        previous: const EmailConfirmationPending(),
        current: authenticated,
      ),
      isTrue,
    );
    expect(
      shouldMergeGuestCartOnAuth(
        previous: const PasswordRecovery(user),
        current: authenticated,
      ),
      isTrue,
    );
    expect(
      shouldMergeGuestCartOnAuth(
        previous: const AuthInitial(),
        current: authenticated,
      ),
      isTrue,
    );
    expect(
      shouldMergeGuestCartOnAuth(previous: null, current: authenticated),
      isTrue,
    );
    expect(
      shouldMergeGuestCartOnAuth(
        previous: const Unauthenticated(),
        current: authenticated,
      ),
      isTrue,
    );
    expect(
      shouldMergeGuestCartOnAuth(
        previous: const AuthError(AuthFailure()),
        current: authenticated,
      ),
      isTrue,
    );

    expect(
      shouldMergeGuestCartOnAuth(
        previous: authenticated,
        current: authenticated,
      ),
      isFalse,
    );
    expect(
      shouldMergeGuestCartOnAuth(
        previous: authenticated,
        current: const Authenticated(renamed),
      ),
      isFalse,
    );
    expect(
      shouldMergeGuestCartOnAuth(
        previous: authenticated,
        current: const Unauthenticated(),
      ),
      isFalse,
    );
    expect(
      shouldMergeGuestCartOnAuth(
        previous: const AuthLoading(),
        current: const Unauthenticated(),
      ),
      isFalse,
    );
  });
}
