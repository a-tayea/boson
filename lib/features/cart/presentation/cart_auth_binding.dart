import 'package:boson/features/auth/presentation/auth_merge_listen_when.dart';
import 'package:boson/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:boson/features/auth/presentation/bloc/auth_state.dart';
import 'package:boson/features/cart/presentation/bloc/cart_bloc.dart';
import 'package:boson/features/cart/presentation/bloc/cart_event.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Forwards auth outcomes to the cart.
///
/// Hosted beside the sign-out listener, above the navigator. Sign-out uses
/// that listener's callback. This widget only dispatches [CartAuthChanged].
/// It does not read cart state or guest storage. A token refresh does not
/// dispatch, and nothing here calls merge_guest_cart.
class CartAuthBinding extends StatefulWidget {
  /// Creates a binding around [child].
  const CartAuthBinding({required this.child, super.key});

  /// The app below the binding. The binding survives route changes.
  final Widget child;

  @override
  State<CartAuthBinding> createState() => _CartAuthBindingState();
}

class _CartAuthBindingState extends State<CartAuthBinding> {
  var _readInitialState = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_readInitialState) {
      return;
    }
    _readInitialState = true;
    _dispatch(context.read<AuthBloc>().state, previous: null);
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listenWhen: _shouldDispatch,
      listener: (context, state) {
        context.read<CartBloc>().add(
          CartAuthChanged(isAuthenticated: state is Authenticated),
        );
      },
      child: widget.child,
    );
  }

  void _dispatch(AuthState current, {required AuthState? previous}) {
    if (!_shouldDispatch(previous, current)) {
      return;
    }
    context.read<CartBloc>().add(
      CartAuthChanged(isAuthenticated: current is Authenticated),
    );
  }
}

bool _shouldDispatch(AuthState? previous, AuthState current) {
  if (shouldMergeGuestCartOnAuth(previous: previous, current: current)) {
    return true;
  }
  if (!_isGuestAuthOutcome(current)) {
    return false;
  }
  // Later Unauthenticated is sign-out. Reset owns that reload.
  if (current is Unauthenticated &&
      previous != null &&
      previous is! AuthInitial &&
      previous is! AuthLoading) {
    return false;
  }
  return previous != current;
}

bool _isGuestAuthOutcome(AuthState state) {
  return state is Unauthenticated ||
      state is PasswordRecovery ||
      state is EmailConfirmationPending;
}
