import 'package:boson/features/auth/domain/entities/app_user.dart';

/// A successful signup.
///
/// A session means the user is signed in. A user without a session means
/// the server is waiting for email confirmation. Neither case is a failure.
sealed class SignUpOutcome {
  const SignUpOutcome();
}

/// Signup returned a session, so the user is signed in.
final class SignUpSession extends SignUpOutcome {
  /// Creates a signed-in signup result.
  const SignUpSession(this.user);

  /// Identity taken from the new session.
  final AppUser user;

  @override
  bool operator ==(Object other) {
    return other is SignUpSession && other.user == user;
  }

  @override
  int get hashCode => user.hashCode;
}

/// Signup created a user and did not create a session.
///
/// Hosted confirmation uses this path. The confirm-email screen does not
/// need the address on this type.
final class SignUpConfirmationPending extends SignUpOutcome {
  /// Creates a confirmation-pending result.
  const SignUpConfirmationPending();

  @override
  bool operator ==(Object other) => other is SignUpConfirmationPending;

  @override
  int get hashCode => runtimeType.hashCode;
}
