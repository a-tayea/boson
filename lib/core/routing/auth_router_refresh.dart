import 'dart:async';

import 'package:boson/features/auth/presentation/bloc/auth_state.dart';
import 'package:flutter/foundation.dart';

/// Notifies the router when [AuthBloc] emits a new state.
///
/// The first redirect reads the current state itself. This only forwards
/// later emissions. Dispose it with the router that listens to it.
class AuthRouterRefresh extends ChangeNotifier {
  /// Listens to [authStates] for the lifetime of this object.
  AuthRouterRefresh(Stream<AuthState> authStates) {
    _subscription = authStates.listen(
      (_) => notifyListeners(),
      onError: (_, _) {},
    );
  }

  late final StreamSubscription<AuthState> _subscription;

  @override
  void dispose() {
    unawaited(_subscription.cancel());
    super.dispose();
  }
}
