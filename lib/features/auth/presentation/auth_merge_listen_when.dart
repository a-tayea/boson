import 'package:boson/features/auth/presentation/bloc/auth_state.dart';

/// Whether a guest cart should merge for this auth transition.
///
/// True only when [current] is [Authenticated] and [previous] is not.
/// A null [previous] counts as not authenticated. Token refresh is an
/// [Authenticated] to [Authenticated] transition and returns false.
bool shouldMergeGuestCartOnAuth({
  required AuthState? previous,
  required AuthState current,
}) {
  return current is Authenticated && previous is! Authenticated;
}
