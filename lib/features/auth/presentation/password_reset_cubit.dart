import 'package:boson/core/error/result.dart';
import 'package:boson/features/auth/domain/use_cases/auth_use_cases.dart';
import 'package:boson/features/auth/presentation/password_reset_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Sends a password-reset email without changing the session.
///
/// The session bloc has no event for this. Its loading state already means a
/// sign-in or sign-up, and the router treats that state as a session command.
final class PasswordResetCubit extends Cubit<PasswordResetState> {
  /// Creates a cubit that calls [resetPassword].
  ///
  /// [onAccepted] runs only after the email is sent, with that request's
  /// attempt id. The cubit does not talk to the session bloc.
  PasswordResetCubit(this._resetPassword, {this.onAccepted})
    : super(const PasswordResetInitial());

  final ResetPassword _resetPassword;
  final void Function(int attempt)? onAccepted;

  /// Sends the reset email for [email]. A second call while one is in flight
  /// is ignored.
  Future<void> submit(String email) async {
    if (state is PasswordResetSubmitting) {
      return;
    }
    emit(const PasswordResetSubmitting());
    final result = await _resetPassword(email: email);
    switch (result) {
      case Ok(:final value):
        // The page may already be gone. The session bloc still needs the id.
        onAccepted?.call(value);
        if (isClosed) {
          return;
        }
        emit(const PasswordResetSent());
      case Err(:final failure):
        if (isClosed) {
          return;
        }
        emit(PasswordResetFailure(failure));
    }
  }
}
