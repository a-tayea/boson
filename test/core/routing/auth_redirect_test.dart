import 'package:boson/core/error/failure.dart';
import 'package:boson/core/routing/auth_redirect.dart';
import 'package:boson/features/auth/domain/entities/app_user.dart';
import 'package:boson/features/auth/presentation/bloc/auth_state.dart';
import 'package:flutter_test/flutter_test.dart';

const _user = AppUser(id: 'alice', email: 'alice@example.com');

void main() {
  final authenticated = Authenticated(_user);
  const unauthenticated = Unauthenticated();
  const initial = AuthInitial();
  const loading = AuthLoading();
  const failure = AuthError(AuthFailure());
  const recovery = PasswordRecovery(_user);
  const pending = EmailConfirmationPending();

  void expectStay(AuthState state, Uri location) {
    expect(
      resolveAuthRedirect(authState: state, location: location),
      isNull,
      reason: '${state.runtimeType} stays at $location',
    );
  }

  void expectGo(AuthState state, Uri location, String target) {
    final first = resolveAuthRedirect(authState: state, location: location);
    expect(first, target, reason: '${state.runtimeType} from $location');
    expect(
      resolveAuthRedirect(authState: state, location: Uri.parse(target)),
      isNull,
      reason: '${state.runtimeType} stops at $target',
    );
  }

  Uri at(String path) => Uri(path: path);

  test('auth initial holds splash and sends every other location there', () {
    expectStay(initial, at('/splash'));
    for (final path in [
      '/',
      '/search',
      '/category/phones',
      '/product/abc',
      '/cart',
      '/login',
      '/reset/new',
      '/login-callback',
      '/missing',
    ]) {
      expectGo(initial, at(path), '/splash');
    }
  });

  test('loading and errors stay on home, search, catalog, and cart routes', () {
    for (final state in [loading, failure, unauthenticated, authenticated]) {
      expectStay(state, at('/'));
      expectStay(state, at('/search'));
      expectStay(state, at('/cart'));
      expectStay(state, at('/category/phones'));
      expectStay(state, at('/product/abc'));
    }
  });

  test('guests stay on public and auth screens', () {
    expectStay(unauthenticated, at('/login'));
    expectStay(unauthenticated, at('/register'));
    expectStay(unauthenticated, at('/confirm-email'));
    expectStay(unauthenticated, at('/reset'));
    expectStay(
      unauthenticated,
      Uri(path: '/login', queryParameters: const {'redirect': '/cart'}),
    );
    expectGo(unauthenticated, at('/splash'), '/');
    expectGo(unauthenticated, at('/login-callback'), '/');
    expectGo(unauthenticated, at('/reset/new'), '/');
    expectStay(unauthenticated, at('/missing'));
  });

  test('guests on order confirmation get a return path', () {
    const orderId = 'a6000000-0000-4000-8000-000000000001';
    for (final path in [
      '/order-confirmation/$orderId',
      '/order-confirmation/not-a-uuid',
    ]) {
      expectGo(
        unauthenticated,
        at(path),
        Uri(path: '/login', queryParameters: {'redirect': path}).toString(),
      );
      expectGo(
        loading,
        at(path),
        Uri(path: '/login', queryParameters: {'redirect': path}).toString(),
      );
      expectGo(
        failure,
        at(path),
        Uri(path: '/login', queryParameters: {'redirect': path}).toString(),
      );
      expectStay(authenticated, at(path));
    }
    expectGo(
      authenticated,
      Uri(
        path: '/login',
        queryParameters: {'redirect': '/order-confirmation/$orderId'},
      ),
      '/order-confirmation/$orderId',
    );
    expectGo(
      authenticated,
      Uri(
        path: '/login',
        queryParameters: {'redirect': '/order-confirmation/not-a-uuid'},
      ),
      '/order-confirmation/not-a-uuid',
    );
  });

  test('guests on order details get a return path', () {
    const orderId = 'a6000000-0000-4000-8000-000000000001';
    for (final path in ['/orders/$orderId', '/orders/not-a-uuid']) {
      expectGo(
        unauthenticated,
        at(path),
        Uri(path: '/login', queryParameters: {'redirect': path}).toString(),
      );
      expectGo(
        loading,
        at(path),
        Uri(path: '/login', queryParameters: {'redirect': path}).toString(),
      );
      expectGo(
        failure,
        at(path),
        Uri(path: '/login', queryParameters: {'redirect': path}).toString(),
      );
      expectStay(authenticated, at(path));
    }
    expectGo(
      authenticated,
      Uri(path: '/login', queryParameters: {'redirect': '/orders/$orderId'}),
      '/orders/$orderId',
    );
    expectGo(
      authenticated,
      Uri(path: '/login', queryParameters: {'redirect': '/orders/not-a-uuid'}),
      '/orders/not-a-uuid',
    );
  });

  test('guests on protected routes get a return path and then stay', () {
    for (final path in [
      '/checkout',
      '/orders',
      '/profile',
      '/wishlist',
      '/profile/edit',
    ]) {
      expectGo(
        unauthenticated,
        at(path),
        Uri(path: '/login', queryParameters: {'redirect': path}).toString(),
      );
    }
  });

  test(
    'loading stays on splash and auth screens and walls protected routes',
    () {
      expectStay(loading, at('/splash'));
      expectStay(loading, at('/login'));
      expectStay(loading, at('/register'));
      expectStay(loading, at('/reset'));
      expectStay(loading, at('/confirm-email'));
      expectStay(loading, at('/reset/new'));
      expectStay(loading, at('/missing'));
      expectStay(loading, at('/cart'));
      expectGo(
        loading,
        at('/checkout'),
        Uri(
          path: '/login',
          queryParameters: const {'redirect': '/checkout'},
        ).toString(),
      );
      expectGo(
        loading,
        at('/login-callback'),
        Uri(
          path: '/login',
          queryParameters: const {'redirect': '/login-callback'},
        ).toString(),
      );
    },
  );

  test('auth error stays where a form can show it', () {
    expectStay(failure, at('/login'));
    expectStay(failure, at('/register'));
    expectStay(failure, at('/confirm-email'));
    expectStay(failure, at('/reset'));
    expectStay(failure, at('/missing'));
    expectGo(failure, at('/splash'), '/login');
    expectGo(failure, at('/reset/new'), '/login');
    expectGo(failure, at('/login-callback'), '/login');
    expectGo(
      failure,
      at('/orders'),
      Uri(
        path: '/login',
        queryParameters: const {'redirect': '/orders'},
      ).toString(),
    );
  });

  test('a signed-in user stays on the shell and protected routes', () {
    for (final path in [
      '/cart',
      '/checkout',
      '/orders',
      '/profile',
      '/profile/edit',
      '/wishlist',
    ]) {
      expectStay(authenticated, at(path));
    }
    expectStay(authenticated, at('/missing'));
  });

  test('a signed-in auth screen follows a safe return path', () {
    expectGo(
      authenticated,
      Uri(path: '/login', queryParameters: const {'redirect': '/cart'}),
      '/cart',
    );
    expectGo(
      authenticated,
      Uri(path: '/login', queryParameters: const {'redirect': '/checkout'}),
      '/checkout',
    );
    const productId = 'a2000000-0000-4000-8000-000000000001';
    expectGo(
      authenticated,
      Uri(path: '/login', queryParameters: {'redirect': '/product/$productId'}),
      '/product/$productId',
    );
    expectGo(
      authenticated,
      Uri(
        path: '/login',
        queryParameters: {
          'redirect': '/product/A2000000-0000-4000-8000-000000000001',
        },
      ),
      '/product/A2000000-0000-4000-8000-000000000001',
    );
    expectGo(
      authenticated,
      Uri(path: '/login', queryParameters: const {'redirect': '/search'}),
      '/search',
    );
    expectGo(authenticated, Uri.parse('/login?redirect=%2Fsearch'), '/search');
    expectGo(
      authenticated,
      Uri(
        path: '/login',
        queryParameters: const {'redirect': '/category/phones'},
      ),
      '/category/phones',
    );
    expectGo(
      authenticated,
      Uri.parse('/login?redirect=%2Fcategory%2Fphones'),
      '/category/phones',
    );
    expectGo(authenticated, at('/splash'), '/');
    expectGo(authenticated, at('/register'), '/');
    expectGo(authenticated, at('/confirm-email'), '/');
    expectGo(authenticated, at('/reset'), '/');
    expectGo(authenticated, at('/reset/new'), '/');
    expectGo(authenticated, at('/login-callback'), '/');
  });

  test('an unsafe return path opens home', () {
    for (final redirect in [
      'https://evil.example',
      '//evil.example',
      '/reset/new',
      '/splash',
      '/login',
      '/missing',
      '/product/abc',
      '/category/',
      '/category/phones/extra',
    ]) {
      expectGo(
        authenticated,
        Uri(path: '/login', queryParameters: {'redirect': redirect}),
        '/',
      );
    }
  });

  test('recovery can stay only on the new-password route', () {
    expectStay(recovery, at('/reset/new'));
    expectStay(recovery, at('/missing'));
    expectStay(recovery, at('/category'));
    expectStay(recovery, at('/product'));
    for (final path in [
      '/',
      '/search',
      '/category/phones',
      '/product/abc',
      '/login',
      '/cart',
      '/splash',
      '/login-callback',
    ]) {
      expectGo(recovery, at(path), '/reset/new');
    }
  });

  test('email confirmation can stay only on its screen', () {
    expectStay(pending, at('/confirm-email'));
    expectStay(pending, at('/missing'));
    for (final path in [
      '/',
      '/search',
      '/category/phones',
      '/product/abc',
      '/login',
      '/cart',
      '/splash',
    ]) {
      expectGo(pending, at(path), '/confirm-email');
    }
  });
}
