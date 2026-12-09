import 'package:boson/features/auth/data/auth_redirect_url.dart';
import 'package:boson/features/auth/data/datasources/auth_remote_data_source.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Calls [GoTrueClient] and leaves errors uncaught.
final class SupabaseAuthDataSource implements AuthRemoteDataSource {
  /// [auth] is the client created during bootstrap.
  const SupabaseAuthDataSource(this._auth);

  final GoTrueClient _auth;

  @override
  Future<AuthResponse> signInWithPassword({
    required String email,
    required String password,
  }) {
    return _auth.signInWithPassword(email: email, password: password);
  }

  @override
  Future<AuthResponse> signUp({
    required String email,
    required String password,
  }) {
    return _auth.signUp(
      email: email,
      password: password,
      emailRedirectTo: authRedirectUrl,
    );
  }

  @override
  Future<void> signOut() => _auth.signOut();

  @override
  Future<void> resetPasswordForEmail({required String email}) {
    return _auth.resetPasswordForEmail(email, redirectTo: authRedirectUrl);
  }

  @override
  Future<UserResponse> updatePassword({required String password}) {
    return _auth.updateUser(UserAttributes(password: password));
  }

  @override
  Session? get currentSession => _auth.currentSession;

  @override
  Stream<AuthState> get authStateChanges => _auth.onAuthStateChange;
}
