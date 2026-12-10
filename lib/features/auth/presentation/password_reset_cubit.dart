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
  PasswordResetCubit(this._resetPassword) : super(const PasswordResetInitial());

  final ResetPassword _resetPassword;

  /// Sends the reset email for [email]. A second call while one is in flight
  /// is ignored.
  Future<void> submit(String email) async {
    if (state is PasswordResetSubmitting) {
      return;
    }
    emit(const PasswordResetSubmitting());
    final result = await _resetPassword(email: email);
    if (isClosed) {
      return;
    }
    switch (result) {
      case Ok():
        emit(const PasswordResetSent());
      case Err(:final failure):
        emit(PasswordResetFailure(failure));
    }
  }
}
