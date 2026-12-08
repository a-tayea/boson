import 'package:boson/core/error/result.dart';
import 'package:boson/core/routing/foundation_page.dart';
import 'package:go_router/go_router.dart';

/// One route. Milestone 2 adds guards. Milestone 3a adds the tabs.
GoRouter buildAppRouter({
  required Future<Result<void>> Function() checkHealth,
}) {
  return GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => FoundationPage(checkHealth: checkHealth),
      ),
    ],
  );
}
