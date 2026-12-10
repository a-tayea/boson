import 'package:boson/core/error/result.dart';
import 'package:boson/core/routing/app_shell.dart';
import 'package:boson/core/routing/auth_redirect.dart';
import 'package:boson/core/routing/foundation_page.dart';
import 'package:boson/core/routing/placeholder_page.dart';
import 'package:boson/core/routing/profile_placeholder_page.dart';
import 'package:boson/core/routing/splash_page.dart';
import 'package:boson/features/auth/presentation/bloc/auth_state.dart';
import 'package:boson/features/auth/presentation/pages/confirm_email_page.dart';
import 'package:boson/features/auth/presentation/pages/login_page.dart';
import 'package:boson/features/auth/presentation/pages/new_password_page.dart';
import 'package:boson/features/auth/presentation/pages/register_page.dart';
import 'package:boson/features/auth/presentation/pages/reset_password_page.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// Shell, splash, and the milestone 2 guards.
///
/// [readAuthState] is read from the redirect. Sign-out runs only from the
/// new-password route's `onExit`, and only while the state is still recovery.
/// System Back on that root route is forwarded into the same callback.
/// The redirect itself never dispatches.
GoRouter buildAppRouter({
  required Future<Result<void>> Function() checkHealth,
  required Listenable refreshListenable,
  required AuthState Function() readAuthState,
  required void Function() requestSignOut,
}) {
  var recoverySignOutSent = false;

  bool leaveRecovery() {
    final authState = readAuthState();
    if (authState is! PasswordRecovery) {
      recoverySignOutSent = false;
      return true;
    }
    if (!recoverySignOutSent) {
      recoverySignOutSent = true;
      requestSignOut();
    }
    return false;
  }

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refreshListenable,
    redirect: (_, state) {
      return resolveAuthRedirect(
        authState: readAuthState(),
        location: state.uri,
      );
    },
    routes: [
      GoRoute(path: '/splash', builder: (context, state) => const SplashPage()),
      GoRoute(path: '/login', builder: (context, state) => const LoginPage()),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterPage(),
      ),
      GoRoute(
        path: '/confirm-email',
        builder: (context, state) => const ConfirmEmailPage(),
      ),
      GoRoute(
        path: '/reset',
        builder: (context, state) => const ResetPasswordPage(),
      ),
      GoRoute(
        path: '/reset/new',
        onExit: (_, _) => leaveRecovery(),
        builder: (context, state) => const NewPasswordPage(),
      ),
      GoRoute(
        path: '/login-callback',
        builder: (context, state) => const SizedBox.shrink(),
      ),
      GoRoute(
        path: '/checkout',
        builder: (context, state) =>
            PlaceholderPage(title: AppLocalizations.of(context).appTitle),
      ),
      GoRoute(
        path: '/wishlist',
        builder: (context, state) =>
            PlaceholderPage(title: AppLocalizations.of(context).appTitle),
      ),
      GoRoute(
        path: '/profile/edit',
        builder: (context, state) =>
            PlaceholderPage(title: AppLocalizations.of(context).appTitle),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                builder: (context, state) =>
                    FoundationPage(checkHealth: checkHealth),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/search',
                builder: (context, state) => PlaceholderPage(
                  title: AppLocalizations.of(context).tabSearch,
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/cart',
                builder: (context, state) => PlaceholderPage(
                  title: AppLocalizations.of(context).tabCart,
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/orders',
                builder: (context, state) => PlaceholderPage(
                  title: AppLocalizations.of(context).tabOrders,
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                builder: (context, state) => const ProfilePlaceholderPage(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}
