import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// Opens [path] and keeps this route's `redirect` query when it has one.
///
/// Sign-in and registration share the return path. The router drops any
/// value that is not one of its own routes.
void openAuthRoute(BuildContext context, String path) {
  final redirect = GoRouterState.of(context).uri.queryParameters['redirect'];
  if (redirect == null || redirect.isEmpty) {
    context.go(path);
    return;
  }
  context.go(
    Uri(path: path, queryParameters: {'redirect': redirect}).toString(),
  );
}
