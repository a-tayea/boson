import 'package:boson/features/auth/presentation/bloc/auth_state.dart';
import 'package:boson/features/catalog/domain/catalog_id.dart';

/// Where the router should go for [authState] and [location].
///
/// Returns null to stay. The same location is never returned. This function
/// does not read the session and does not dispatch events. [AuthInitial] only
/// means "keep the splash up".
String? resolveAuthRedirect({
  required AuthState authState,
  required Uri location,
}) {
  final path = location.path.isEmpty ? '/' : location.path;
  final kind = _kindOf(path);
  final target = _target(
    authState: authState,
    location: location,
    path: path,
    kind: kind,
  );
  if (target == null || target == _canonical(location)) {
    return null;
  }
  return target;
}

const _splashPath = '/splash';
const _homePath = '/';
const _searchPath = '/search';
const _cartPath = '/cart';
const _loginPath = '/login';
const _registerPath = '/register';
const _confirmEmailPath = '/confirm-email';
const _resetPath = '/reset';
const _resetNewPath = '/reset/new';
const _callbackPath = '/login-callback';

const _protectedPaths = <String>{
  '/orders',
  '/profile',
  '/profile/edit',
  '/checkout',
  '/wishlist',
};

/// Paths a signed-in user may be sent back to. Anything else is dropped.
const _safeReturnPaths = <String>{
  _homePath,
  _searchPath,
  _cartPath,
  ..._protectedPaths,
};

/// `/category/<slug>` and `/product/<id>` are public catalog routes.
///
/// A path with any other shape stays unknown. Recovery and email confirmation
/// may remain on an unknown path, so these two must not be left unclassified.
bool _isPublicCatalog(String path) {
  final segments = path.split('/');
  if (segments.length != 3 || segments[0].isNotEmpty || segments[2].isEmpty) {
    return false;
  }
  final head = segments[1];
  return head == 'category' || head == 'product';
}

enum _LocationKind {
  splash,
  publicShell,
  protected,
  authScreen,
  recovery,
  callback,
  unknown,
}

_LocationKind _kindOf(String path) {
  if (path == _splashPath) {
    return _LocationKind.splash;
  }
  if (path == _homePath ||
      path == _searchPath ||
      path == _cartPath ||
      _isPublicCatalog(path)) {
    return _LocationKind.publicShell;
  }
  if (_protectedPaths.contains(path) ||
      _isOrderConfirmation(path) ||
      _isOrderDetails(path)) {
    return _LocationKind.protected;
  }
  if (path == _loginPath ||
      path == _registerPath ||
      path == _confirmEmailPath ||
      path == _resetPath) {
    return _LocationKind.authScreen;
  }
  if (path == _resetNewPath) {
    return _LocationKind.recovery;
  }
  if (path == _callbackPath) {
    return _LocationKind.callback;
  }
  return _LocationKind.unknown;
}

String? _target({
  required AuthState authState,
  required Uri location,
  required String path,
  required _LocationKind kind,
}) {
  return switch (authState) {
    AuthInitial() => kind == _LocationKind.splash ? null : _splashPath,
    AuthLoading() => switch (kind) {
      _LocationKind.protected ||
      _LocationKind.callback => _loginWithReturn(path),
      _ => null,
    },
    AuthError() => switch (kind) {
      _LocationKind.publicShell ||
      _LocationKind.authScreen ||
      _LocationKind.unknown => null,
      _LocationKind.protected => _loginWithReturn(path),
      _LocationKind.splash ||
      _LocationKind.recovery ||
      _LocationKind.callback => _loginPath,
    },
    Unauthenticated() => switch (kind) {
      _LocationKind.publicShell ||
      _LocationKind.authScreen ||
      _LocationKind.unknown => null,
      _LocationKind.protected => _loginWithReturn(path),
      _LocationKind.splash ||
      _LocationKind.callback ||
      _LocationKind.recovery => _homePath,
    },
    Authenticated() => switch (kind) {
      _LocationKind.publicShell ||
      _LocationKind.protected ||
      _LocationKind.unknown => null,
      _LocationKind.splash ||
      _LocationKind.authScreen ||
      _LocationKind.recovery ||
      _LocationKind.callback => _signedInEntry(location),
    },
    PasswordRecovery() => switch (kind) {
      _LocationKind.unknown || _LocationKind.recovery => null,
      _ => _resetNewPath,
    },
    EmailConfirmationPending() => switch (kind) {
      _LocationKind.unknown => null,
      _ when path == _confirmEmailPath => null,
      _ => _confirmEmailPath,
    },
  };
}

String _loginWithReturn(String path) {
  return Uri(path: _loginPath, queryParameters: {'redirect': path}).toString();
}

/// A return path is accepted only when it is one of the app's own routes.
String _signedInEntry(Uri location) {
  final requested = location.queryParameters['redirect'];
  if (requested != null && _isSafeReturnPath(requested)) {
    return requested;
  }
  return _homePath;
}

/// Protected paths, `/search`, `/category/<slug>`, `/product/<catalog id>`,
/// `/order-confirmation/<id>`, and `/orders/<id>`.
bool _isSafeReturnPath(String path) {
  if (_safeReturnPaths.contains(path) ||
      _isOrderConfirmation(path) ||
      _isOrderDetails(path) ||
      _isCategoryPath(path)) {
    return true;
  }
  final segments = path.split('/');
  if (segments.length != 3 ||
      segments[0].isNotEmpty ||
      segments[1] != 'product') {
    return false;
  }
  final id = segments[2];
  return id.isNotEmpty && isCatalogId(id);
}

/// `/category/<slug>` with a non-empty slug, matching the public catalog route.
bool _isCategoryPath(String path) {
  final segments = path.split('/');
  return segments.length == 3 &&
      segments[0].isEmpty &&
      segments[1] == 'category' &&
      segments[2].isNotEmpty;
}

/// `/order-confirmation/<id>`, including an id that is not a uuid.
///
/// The confirmation page treats a bad id as not found. The route is still
/// protected so a guest cannot open it.
bool _isOrderConfirmation(String path) {
  final segments = path.split('/');
  if (segments.length != 3 || segments[0].isNotEmpty || segments[2].isEmpty) {
    return false;
  }
  return segments[1] == 'order-confirmation';
}

/// `/orders/<id>`, including an id that is not a uuid.
///
/// The details page treats a bad id as not found. The route is still
/// protected so a guest cannot open it.
bool _isOrderDetails(String path) {
  final segments = path.split('/');
  if (segments.length != 3 || segments[0].isNotEmpty || segments[2].isEmpty) {
    return false;
  }
  return segments[1] == 'orders';
}

String _canonical(Uri uri) {
  final path = uri.path.isEmpty ? '/' : uri.path;
  if (uri.queryParameters.isEmpty) {
    return path;
  }
  return Uri(path: path, queryParameters: uri.queryParameters).toString();
}
