import 'package:boson/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:boson/features/auth/presentation/bloc/auth_state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Whether user-scoped state should clear for this step.
///
/// True only when a session was already held and [current] is signed out.
/// Startup reaches [Unauthenticated] with [hadSession] false.
bool shouldResetUserScopedState({
  required bool hadSession,
  required AuthState current,
}) {
  return hadSession && current is Unauthenticated;
}

/// One listener step.
///
/// [Authenticated] and [PasswordRecovery] mark the session as held.
/// [AuthLoading] and [AuthError] leave that mark unchanged. A reset clears it.
({bool hadSession, bool shouldReset}) applySessionReset({
  required bool hadSession,
  required AuthState current,
}) {
  final shouldReset = shouldResetUserScopedState(
    hadSession: hadSession,
    current: current,
  );
  if (current is Authenticated || current is PasswordRecovery) {
    return (hadSession: true, shouldReset: false);
  }
  if (shouldReset) {
    return (hadSession: false, shouldReset: true);
  }
  return (hadSession: hadSession, shouldReset: false);
}

/// Calls [onSignedOut] when a held session becomes [Unauthenticated].
///
/// The bool starts from the bloc's current state, because a listener does
/// not see the state that was already current when it subscribed.
class SignOutResetListener extends StatefulWidget {
  /// Creates a listener that calls [onSignedOut] after a held session ends.
  const SignOutResetListener({
    required this.onSignedOut,
    required this.child,
    super.key,
  });

  /// Clears user-scoped blocs. Empty until those blocs exist.
  final VoidCallback onSignedOut;

  /// The app below the listener. The listener survives route changes.
  final Widget child;

  @override
  State<SignOutResetListener> createState() => _SignOutResetListenerState();
}

class _SignOutResetListenerState extends State<SignOutResetListener> {
  var _hadSession = false;
  var _readInitialState = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_readInitialState) {
      return;
    }
    _readInitialState = true;
    final state = context.read<AuthBloc>().state;
    _hadSession = state is Authenticated || state is PasswordRecovery;
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) {
        final step = applySessionReset(hadSession: _hadSession, current: state);
        _hadSession = step.hadSession;
        if (step.shouldReset) {
          widget.onSignedOut();
        }
      },
      child: widget.child,
    );
  }
}
