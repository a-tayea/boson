import 'package:boson/core/routing/app_shell.dart';
import 'package:boson/core/routing/auth_redirect.dart';
import 'package:boson/core/routing/splash_hold.dart';
import 'package:boson/core/routing/splash_page.dart';
import 'package:boson/core/routing/unknown_route_page.dart';
import 'package:boson/features/auth/presentation/bloc/auth_state.dart';
import 'package:boson/features/auth/presentation/pages/confirm_email_page.dart';
import 'package:boson/features/auth/presentation/pages/login_page.dart';
import 'package:boson/features/auth/presentation/pages/new_password_page.dart';
import 'package:boson/features/auth/presentation/pages/register_page.dart';
import 'package:boson/features/auth/presentation/pages/reset_password_page.dart';
import 'package:boson/features/cart/presentation/pages/cart_page.dart';
import 'package:boson/features/catalog/domain/repositories/catalog_repository.dart';
import 'package:boson/features/catalog/domain/use_cases/catalog_use_cases.dart';
import 'package:boson/features/catalog/presentation/catalog_list_sync.dart';
import 'package:boson/features/catalog/presentation/pages/category_page.dart';
import 'package:boson/features/catalog/presentation/pages/home_page.dart';
import 'package:boson/core/routing/product_details_entry.dart';
import 'package:boson/features/catalog/presentation/pages/search_page.dart';
import 'package:boson/features/orders/domain/repositories/order_repository.dart';
import 'package:boson/features/orders/domain/use_cases/order_use_cases.dart';
import 'package:boson/features/orders/presentation/order_confirmation_cubit.dart';
import 'package:boson/features/orders/presentation/pages/checkout_page.dart';
import 'package:boson/features/orders/presentation/pages/order_confirmation_page.dart';
import 'package:boson/features/orders/presentation/pages/order_details_page.dart';
import 'package:boson/features/orders/presentation/pages/orders_page.dart';
import 'package:boson/features/profile/presentation/pages/edit_profile_page.dart';
import 'package:boson/features/profile/presentation/pages/profile_page.dart';
import 'package:boson/features/wishlist/presentation/pages/wishlist_page.dart';
import 'package:boson/features/catalog/presentation/product_details_cubit.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

/// Shell, splash, catalog, and the auth guards.
///
/// [readAuthState] is read from the redirect. Sign-out runs only from the
/// new-password route's `onExit`, and only while the state is still recovery.
/// System Back on that root route is forwarded into the same callback.
/// The redirect itself never dispatches.
///
/// [splashHold] keeps the splash up for its minimum time. Without one the
/// router leaves as soon as the session is known.
GoRouter buildAppRouter({
  required Listenable refreshListenable,
  required AuthState Function() readAuthState,
  required void Function() requestSignOut,
  SplashHold? splashHold,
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
    refreshListenable: Listenable.merge([refreshListenable, splashHold]),
    errorBuilder: (context, state) => const UnknownRoutePage(),
    redirect: (_, state) {
      if (state.uri.path == '/splash' && (splashHold?.isHolding ?? false)) {
        return null;
      }
      return resolveAuthRedirect(
        authState: readAuthState(),
        location: state.uri,
      );
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => SplashPage(onSeen: splashHold?.release),
      ),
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
        builder: (context, state) => const CheckoutPage(),
      ),
      GoRoute(
        path: '/order-confirmation/:id',
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return BlocProvider(
            create: (context) => OrderConfirmationCubit(
              GetOrderDetails(context.read<OrderRepository>()),
              orderId: id,
            ),
            child: const OrderConfirmationPage(),
          );
        },
      ),
      GoRoute(
        path: '/orders/:id',
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return OrderDetailsPage(orderId: id);
        },
      ),
      GoRoute(
        path: '/wishlist',
        builder: (context, state) => const WishlistPage(),
      ),
      GoRoute(
        path: '/profile/edit',
        builder: (context, state) => const EditProfilePage(),
      ),
      GoRoute(
        path: '/product/:id',
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return BlocProvider(
            create: (context) => ProductDetailsCubit(
              GetProductDetails(context.read<CatalogRepository>()),
              productId: id,
            ),
            child: ProductDetailsEntry(productId: id),
          );
        },
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return CatalogListSync(
            key: const ValueKey('catalog-list-sync'),
            child: AppShell(navigationShell: navigationShell),
          );
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                builder: (context, state) => const HomePage(),
                routes: [
                  GoRoute(
                    path: 'category/:slug',
                    builder: (context, state) => const CategoryPage(),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/search',
                builder: (context, state) => const SearchPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/cart',
                builder: (context, state) => const CartPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/orders',
                builder: (context, state) => const OrdersPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                builder: (context, state) => const ProfilePage(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}
