import 'package:boson/features/auth/presentation/auth_merge_listen_when.dart';
import 'package:boson/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:boson/features/auth/presentation/bloc/auth_state.dart';
import 'package:boson/features/wishlist/presentation/bloc/wishlist_bloc.dart';
import 'package:boson/features/wishlist/presentation/bloc/wishlist_event.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Loads wishlist ids when a session becomes signed in.
///
/// Hosted beside the sign-out listener, above the navigator. Sign-out uses
/// that listener's callback. This widget only loads. A token refresh does
/// not load.
class WishlistAuthBinding extends StatefulWidget {
  /// Creates a binding around [child].
  const WishlistAuthBinding({required this.child, super.key});

  /// The app below the binding. The binding survives route changes.
  final Widget child;

  @override
  State<WishlistAuthBinding> createState() => _WishlistAuthBindingState();
}

class _WishlistAuthBindingState extends State<WishlistAuthBinding> {
  var _readInitialState = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_readInitialState) {
      return;
    }
    _readInitialState = true;
    final auth = context.read<AuthBloc>().state;
    if (shouldMergeGuestCartOnAuth(previous: null, current: auth)) {
      context.read<WishlistBloc>().add(const WishlistLoadRequested());
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listenWhen: (previous, current) =>
          shouldMergeGuestCartOnAuth(previous: previous, current: current),
      listener: (context, state) {
        context.read<WishlistBloc>().add(const WishlistLoadRequested());
      },
      child: widget.child,
    );
  }
}
