import 'package:boson/core/error/result.dart';
import 'package:boson/features/auth/domain/entities/app_user.dart';
import 'package:boson/features/auth/domain/entities/auth_change.dart';
import 'package:boson/features/auth/domain/entities/sign_up_outcome.dart';
import 'package:boson/features/auth/domain/repositories/auth_repository.dart';

/// Signs in with email and password.
///
/// Forwards to [AuthRepository]. The bloc calls this instead of Supabase.
final class SignIn {
  /// Creates a use case that calls [repository].
  const SignIn(this._repository);

  final AuthRepository _repository;

  /// Returns the repository result for [email] and [password].
  Future<Result<AppUser>> call({
    required String email,
    required String password,
  }) {
    return _repository.signIn(email: email, password: password);
  }
}

/// Creates an account with email and password.
final class SignUp {
  /// Creates a use case that calls [repository].
  const SignUp(this._repository);

  final AuthRepository _repository;

  /// Returns the repository result for [email] and [password].
  Future<Result<SignUpOutcome>> call({
    required String email,
    required String password,
  }) {
    return _repository.signUp(email: email, password: password);
  }
}

/// Signs out this device's session.
final class SignOut {
  /// Creates a use case that calls [repository].
  const SignOut(this._repository);

  final AuthRepository _repository;

  /// Returns the repository result.
  Future<Result<void>> call() => _repository.signOut();
}

/// Records the sign-out fence before the sign-out call awaits.
final class CaptureSignOutFence {
  /// Creates a use case that calls [repository].
  const CaptureSignOutFence(this._repository);

  final AuthRepository _repository;

  /// Returns the highest reset attempt already issued.
  int call() => _repository.captureSignOutFence();
}

/// Drops a retained recovery session without signing out.
final class DiscardRecoveryAttempt {
  /// Creates a use case that calls [repository].
  const DiscardRecoveryAttempt(this._repository);

  final AuthRepository _repository;

  /// Drops [attempt]. A missing attempt is ignored by the repository.
  void call(int attempt) => _repository.discardRecoveryAttempt(attempt);
}

/// Signs out a rejected recovery session when it is still current.
///
/// Forwards the repository call directly. An `async` wrapper would await
/// before GoTrue sign-out starts, and a sign-in could replace the session
/// in that gap.
final class SignOutRecoveryIfCurrent {
  /// Creates a use case that calls [repository].
  const SignOutRecoveryIfCurrent(this._repository);

  final AuthRepository _repository;

  /// True when sign-out started because [attempt] was still current.
  Future<Result<bool>> call(int attempt) {
    return _repository.signOutRecoveryIfCurrent(attempt);
  }
}

/// Sends a password-reset email.
final class ResetPassword {
  /// Creates a use case that calls [repository].
  const ResetPassword(this._repository);

  final AuthRepository _repository;

  /// Returns the attempt id stored for [email], or the send failure.
  Future<Result<int>> call({required String email}) {
    return _repository.resetPassword(email: email);
  }
}

/// Sets a new password on the current session.
final class UpdatePassword {
  /// Creates a use case that calls [repository].
  const UpdatePassword(this._repository);

  final AuthRepository _repository;

  /// Returns the repository result for [password].
  Future<Result<AppUser>> call({required String password}) {
    return _repository.updatePassword(password: password);
  }
}

/// Reads the in-memory session.
final class GetCurrentUser {
  /// Creates a use case that calls [repository].
  const GetCurrentUser(this._repository);

  final AuthRepository _repository;

  /// Returns the repository result. This does not call the network.
  Result<AppUser?> call() => _repository.getCurrentUser();
}

/// Forwards the session-change stream.
///
/// The bloc listens here so it never imports a GoTrue event.
final class WatchAuthChanges {
  /// Creates a use case that calls [repository].
  const WatchAuthChanges(this._repository);

  final AuthRepository _repository;

  /// Returns the repository stream.
  Stream<AuthChange> call() => _repository.watchAuthChanges();
}
