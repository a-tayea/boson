import 'package:supabase_flutter/supabase_flutter.dart';

/// GoTrue calls used by the auth repository.
///
/// Methods let SDK exceptions propagate. The repository maps them.
abstract interface class AuthRemoteDataSource {
  /// Signs in with email and password.
  Future<AuthResponse> signInWithPassword({
    required String email,
    required String password,
  });

  /// Creates an account. The redirect is applied by the implementation.
  Future<AuthResponse> signUp({
    required String email,
    required String password,
  });

  /// Signs out this device's session.
  Future<void> signOut();

  /// Sends a password-reset email. The redirect is applied by the implementation.
  Future<void> resetPasswordForEmail({required String email});

  /// Sets a new password on the current session.
  Future<UserResponse> updatePassword({required String password});

  /// The in-memory session, or null when signed out.
  Session? get currentSession;

  /// Session events from the auth client.
  ///
  /// Errors are forwarded. The repository does not turn them into events.
  Stream<AuthState> get authStateChanges;
}
