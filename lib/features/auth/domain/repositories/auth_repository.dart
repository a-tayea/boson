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

  /// Marks reset attempts already issued as covered by the next sign-out.
  ///
  /// Synchronous. Call it before [signOut] awaits, so a reset that stores its
  /// verifier afterward is not covered.
  int captureSignOutFence();

  /// Drops the recovery session retained for [attempt].
  ///
  /// Does not sign out. The session bloc calls this when it accepts the
  /// recovery, and when a sign-out command is already clearing the session.
  void discardRecoveryAttempt(int attempt);

  /// Signs out only when [attempt] is still GoTrue's current session.
  ///
  /// The identity check and the start of sign-out are synchronous. A sign-in
  /// that completes later cannot be the session this call removes. False
  /// means the recovery session was already replaced or was not retained.
  /// The retained session is dropped either way.
  Future<Result<bool>> signOutRecoveryIfCurrent(int attempt);

  /// Sends a password-reset email for [email].
  ///
  /// The value is the attempt stored for that request. A failed send does
  /// not return an attempt.
  Future<Result<int>> resetPassword({required String email});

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
