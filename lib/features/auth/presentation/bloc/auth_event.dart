import 'package:boson/features/auth/domain/entities/auth_change.dart';
import 'package:equatable/equatable.dart';

/// An auth command or a mapped session change.
sealed class AuthEvent extends Equatable {
  const AuthEvent();

  @override
  List<Object?> get props => const [];
}

/// Email and password sign-in.
final class SignInRequested extends AuthEvent {
  /// Creates a sign-in request. [email] and [password] are forwarded unchanged.
  const SignInRequested({required this.email, required this.password});

  /// Submitted email.
  final String email;

  /// Submitted password.
  final String password;

  @override
  List<Object?> get props => [email, password];
}

/// Email and password registration.
final class SignUpRequested extends AuthEvent {
  /// Creates a registration request.
  const SignUpRequested({required this.email, required this.password});

  /// Submitted email.
  final String email;

  /// Submitted password.
  final String password;

  @override
  List<Object?> get props => [email, password];
}

/// Sign out this device.
final class SignOutRequested extends AuthEvent {
  /// Creates a sign-out request.
  const SignOutRequested();
}

/// A reset email was accepted, so its recovery link may now be opened.
///
/// This does not change the session and does not replace the current command.
final class RecoveryLinkExpected extends AuthEvent {
  /// Creates an expectation for [attempt].
  const RecoveryLinkExpected(this.attempt);

  /// Attempt returned by the successful reset request.
  final int attempt;

  @override
  List<Object?> get props => [attempt];
}

/// A session change observed on the auth stream.
///
/// [observedGeneration] is the command generation when the listener saw
/// [change]. [callGeneration] is the SDK call that emitted it, when the
/// event came from a sign-in, sign-up, update-password, or sign-out call.
final class AuthStateChanged extends AuthEvent {
  /// Creates a session-change event.
  const AuthStateChanged(
    this.change, {
    required this.observedGeneration,
    this.callGeneration,
  });

  /// Domain session change.
  final AuthChange change;

  /// [_generation] at observation time. A command that starts afterward
  /// makes a queued startup snapshot stale.
  final int observedGeneration;

  /// Generation of the SDK call that emitted [change], or null when the
  /// event did not come from one of those calls.
  final int? callGeneration;

  @override
  List<Object?> get props => [change, observedGeneration, callGeneration];
}

/// Set a new password on the current recovery session.
final class UpdatePasswordRequested extends AuthEvent {
  /// Creates a password-update request.
  const UpdatePasswordRequested({required this.password});

  /// Submitted password.
  final String password;

  @override
  List<Object?> get props => [password];
}

/// Splash gave up waiting for the startup snapshot.
final class BootstrapTimedOut extends AuthEvent {
  /// Creates a bootstrap-timeout event.
  const BootstrapTimedOut();
}
