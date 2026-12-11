import 'package:boson/core/error/failure.dart';
import 'package:boson/features/auth/domain/entities/app_user.dart';
import 'package:equatable/equatable.dart';

/// The session state the rest of the app is allowed to branch on.
sealed class AuthState extends Equatable {
  const AuthState();

  @override
  List<Object?> get props => const [];
}

/// The bloc has not yet read a snapshot or a command.
final class AuthInitial extends AuthState {
  /// Creates the startup state.
  const AuthInitial();
}

/// A sign-in or sign-up request is in progress.
final class AuthLoading extends AuthState {
  /// Creates the in-progress state.
  const AuthLoading();
}

/// A normal signed-in session.
final class Authenticated extends AuthState {
  /// Creates a signed-in state for [user].
  const Authenticated(this.user);

  /// Identity from the session.
  final AppUser user;

  @override
  List<Object?> get props => [user];
}

/// No session the app should treat as signed in.
final class Unauthenticated extends AuthState {
  /// Creates the signed-out state.
  const Unauthenticated();
}

/// Registration created a user and did not create a session.
final class EmailConfirmationPending extends AuthState {
  /// Creates the confirmation-pending state.
  const EmailConfirmationPending();
}

/// A recovery session is waiting for a new password.
///
/// [failure] is set when the latest password update failed and the recovery
/// session is still present.
final class PasswordRecovery extends AuthState {
  /// Creates a recovery state for [user].
  const PasswordRecovery(this.user, {this.failure});

  /// Identity from the recovery session.
  final AppUser user;

  /// The latest password update failed.
  final Failure? failure;

  @override
  List<Object?> get props => [user, failure];
}

/// A sign-in or sign-up failed and did not leave a different session.
final class AuthError extends AuthState {
  /// Creates an error state for [failure].
  const AuthError(this.failure);

  /// Typed failure from the command.
  final Failure failure;

  @override
  List<Object?> get props => [failure];
}
