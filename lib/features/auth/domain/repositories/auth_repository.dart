import 'package:boson/core/error/result.dart';
import 'package:boson/features/auth/domain/entities/app_user.dart';
import 'package:boson/features/auth/domain/entities/auth_change.dart';
import 'package:boson/features/auth/domain/entities/sign_up_outcome.dart';

/// Email and password auth, mapped to [AppUser] and [Result].
///
/// Implementations catch SDK exceptions at this boundary. Callers do not
/// see a session or a GoTrue user. Auth failures carry no message.
abstract interface class AuthRepository {
  /// Signs in with [email] and [password].
  ///
  /// A response with no session is an auth failure. The password and email
  /// are forwarded unchanged.
  Future<Result<AppUser>> signIn({
    required String email,
    required String password,
  });

  /// Creates an account with [email] and [password].
  ///
  /// A session becomes [SignUpSession]. A user without a session becomes
  /// [SignUpConfirmationPending]. The profile and cart are created by the
  /// database trigger, not by this call.
  Future<Result<SignUpOutcome>> signUp({
    required String email,
    required String password,
  });

  /// Signs out this device's session.
  Future<Result<void>> signOut();

  /// Sends a password-reset email for [email].
  Future<Result<void>> resetPassword({required String email});

  /// Sets a new password on the current session.
  ///
  /// A missing session is an auth failure.
  Future<Result<AppUser>> updatePassword({required String password});

  /// The session already restored in memory.
  ///
  /// `Ok(null)` means nobody is signed in. That is not an auth failure.
  /// This read does not call the network.
  Result<AppUser?> getCurrentUser();

  /// Session changes after [getCurrentUser].
  ///
  /// Errors from the auth client pass through. They are not session changes.
  Stream<AuthChange> watchAuthChanges();
}
