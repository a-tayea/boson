import 'package:boson/core/error/failure.dart';
import 'package:equatable/equatable.dart';

/// Sending a reset email. This is not a session state.
sealed class PasswordResetState extends Equatable {
  const PasswordResetState();

  @override
  List<Object?> get props => const [];
}

/// The form has not been submitted.
final class PasswordResetInitial extends PasswordResetState {
  /// Creates the idle state.
  const PasswordResetInitial();
}

/// The reset email request is in flight.
final class PasswordResetSubmitting extends PasswordResetState {
  /// Creates the in-flight state.
  const PasswordResetSubmitting();
}

/// The reset email was accepted.
final class PasswordResetSent extends PasswordResetState {
  /// Creates the sent state.
  const PasswordResetSent();
}

/// The reset email was rejected.
final class PasswordResetFailure extends PasswordResetState {
  /// Creates a failure state for [failure].
  const PasswordResetFailure(this.failure);

  /// Typed failure from the repository.
  final Failure failure;

  @override
  List<Object?> get props => [failure];
}
