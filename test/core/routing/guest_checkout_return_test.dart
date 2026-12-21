import 'dart:async';

import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/core/routing/app_router.dart';
import 'package:boson/core/routing/auth_router_refresh.dart';
import 'package:boson/core/theme/boson_theme.dart';
import 'package:boson/features/auth/domain/entities/app_user.dart';
import 'package:boson/features/auth/domain/entities/auth_change.dart';
import 'package:boson/features/auth/domain/repositories/auth_repository.dart';
import 'package:boson/features/auth/domain/use_cases/auth_use_cases.dart';
import 'package:boson/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:boson/features/auth/presentation/bloc/auth_state.dart';
import 'package:boson/features/auth/presentation/pages/login_page.dart';
import 'package:boson/features/cart/domain/entities/cart_line.dart';
import 'package:boson/features/cart/domain/entities/guest_cart_item.dart';
import 'package:boson/features/cart/domain/entities/guest_cart_merge_result.dart';
import 'package:boson/features/cart/domain/repositories/cart_repository.dart';
import 'package:boson/features/cart/domain/use_cases/cart_use_cases.dart';
import 'package:boson/features/cart/presentation/bloc/cart_bloc.dart';
import 'package:boson/features/cart/presentation/bloc/cart_state.dart';
import 'package:boson/features/cart/presentation/cart_auth_binding.dart';
import 'package:boson/features/catalog/domain/entities/category.dart';
import 'package:boson/features/catalog/domain/entities/product.dart';
import 'package:boson/features/catalog/domain/entities/product_listing.dart';
import 'package:boson/features/catalog/domain/entities/product_variant_listing.dart';
import 'package:boson/features/catalog/domain/product_list_query.dart';
import 'package:boson/features/catalog/domain/repositories/catalog_repository.dart';
import 'package:boson/features/catalog/domain/use_cases/catalog_use_cases.dart';
import 'package:boson/features/catalog/presentation/bloc/home_product_list_bloc.dart';
import 'package:boson/features/catalog/presentation/bloc/search_product_list_bloc.dart';
import 'package:boson/features/catalog/presentation/catalog_image_urls.dart';
import 'package:boson/features/orders/domain/entities/cart_total.dart';
import 'package:boson/features/orders/domain/repositories/order_repository.dart';
import 'package:boson/features/orders/domain/use_cases/order_use_cases.dart';
import 'package:boson/features/orders/presentation/bloc/order_bloc.dart';
import 'package:boson/features/orders/presentation/pages/checkout_page.dart';
import 'package:boson/features/profile/domain/entities/profile.dart';
import 'package:boson/features/profile/domain/repositories/profile_repository.dart';
import 'package:boson/features/profile/domain/use_cases/profile_use_cases.dart';
import 'package:boson/features/profile/presentation/profile_cubit.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockCartRepository extends Mock implements CartRepository {}

class _MockOrderRepository extends Mock implements OrderRepository {}

class _MockProfileRepository extends Mock implements ProfileRepository {}

const _alice = AppUser(id: 'alice', email: 'alice@example.com');
const _variantId = 'a3000000-0000-4000-8000-000000000001';
const _productId = 'a2000000-0000-4000-8000-000000000001';
const _guestItem = GuestCartItem(variantId: _variantId, qty: 1);
const _listing = ProductVariantListing(
  id: _variantId,
  productId: _productId,
  productName: 'Galaxy S24 Ultra 5G',
  color: 'Titanium Gray',
  storageOrSize: '256 GB',
  pricePiasters: 4899000,
  stock: 24,
  thumbnailPath: null,
  imagePaths: [],
);
final _mergedLine = CartLine(
  id: 'a4000000-0000-4000-8000-000000000001',
  createdAt: DateTime.utc(2026, 6, 17, 17),
  variantId: _variantId,
  productId: _productId,
  quantity: 1,
  unitPricePiasters: 4899000,
  name: 'Galaxy S24 Ultra 5G',
  color: 'Titanium Gray',
  storageOrSize: '256 GB',
  thumbnailPath: null,
  stock: 24,
  isAvailable: true,
  isShort: false,
);
const _profile = Profile(
  id: 'alice',
  fullName: 'Ada',
  phone: '+201012345678',
  addressLine: '14 El Tahrir',
  city: 'Giza',
  area: 'Dokki',
);
const _total = CartTotal(subtotal: 4899000, shipping: 5000, total: 4904000);

void main() {
  late _MockAuthRepository authRepository;
  late _MockCartRepository cartRepository;
  late _MockOrderRepository orderRepository;
  late _MockProfileRepository profileRepository;
  late StreamController<AuthChange> changes;
  late AuthBloc authBloc;
  late AuthRouterRefresh refresh;
  late GoRouter router;
  CartBloc? cartBloc;
  OrderBloc? orderBloc;
  ProfileCubit? profileCubit;
  HomeProductListBloc? homeBloc;
  SearchProductListBloc? searchBloc;

  setUpAll(() {
    registerFallbackValue(<String>[]);
    registerFallbackValue(<GuestCartItem>[]);
  });

  setUp(() {
    authRepository = _MockAuthRepository();
    cartRepository = _MockCartRepository();
    orderRepository = _MockOrderRepository();
    profileRepository = _MockProfileRepository();
    changes = StreamController<AuthChange>.broadcast();
    when(authRepository.watchAuthChanges).thenAnswer((_) => changes.stream);
    when(authRepository.getCurrentUser).thenReturn(const Ok(_alice));
    when(cartRepository.flushGuestWrites)
        .thenAnswer((_) async => const Ok<void>(null));
    when(cartRepository.readGuestCart)
        .thenAnswer((_) async => const Ok([_guestItem]));
    when(() => cartRepository.writeGuestCart(any()))
        .thenAnswer((_) async => const Ok<void>(null));
    when(cartRepository.clearGuestCart)
        .thenAnswer((_) async => const Ok<void>(null));
    when(cartRepository.getCart).thenAnswer((_) async => Ok([_mergedLine]));
    when(() => cartRepository.mergeGuestCart(any())).thenAnswer(
      (_) async => Ok(
        GuestCartMergeResult(cart: [_mergedLine], adjusted: [], removed: []),
      ),
    );
    when(orderRepository.getCartTotal)
        .thenAnswer((_) async => const Ok(_total));
    when(profileRepository.getProfile)
        .thenAnswer((_) async => const Ok(_profile));
    authBloc = AuthBloc(
      signIn: SignIn(authRepository),
      signUp: SignUp(authRepository),
      signOut: SignOut(authRepository),
      captureSignOutFence: CaptureSignOutFence(authRepository),
      discardRecoveryAttempt: DiscardRecoveryAttempt(authRepository),
      signOutRecoveryIfCurrent: SignOutRecoveryIfCurrent(authRepository),
      updatePassword: UpdatePassword(authRepository),
      getCurrentUser: GetCurrentUser(authRepository),
      watchAuthChanges: WatchAuthChanges(authRepository),
    );
    refresh = AuthRouterRefresh(authBloc.stream);
    router = buildAppRouter(
      refreshListenable: refresh,
      readAuthState: () => authBloc.state,
      requestSignOut: () {},
    );
  });

  tearDown(() async {
    router.dispose();
    refresh.dispose();
    await authBloc.close();
    final cart = cartBloc;
    if (cart != null && !cart.isClosed) {
      unawaited(cart.close());
    }
    final orders = orderBloc;
    if (orders != null && !orders.isClosed) {
      unawaited(orders.close());
    }
    final profile = profileCubit;
    if (profile != null && !profile.isClosed) {
      unawaited(profile.close());
    }
    final home = homeBloc;
    if (home != null && !home.isClosed) {
      unawaited(home.close());
    }
    final search = searchBloc;
    if (search != null && !search.isClosed) {
      unawaited(search.close());
    }
    cartBloc = null;
    orderBloc = null;
    profileCubit = null;
    homeBloc = null;
    searchBloc = null;
    await changes.close();
  });

  /// The session stream and the bloc listen from [setUp], outside this clock.
  Future<void> send(WidgetTester tester, AuthChange change) {
    return tester
        .runAsync(() async {
          changes.add(change);
          await Future<void>.delayed(Duration.zero);
          await Future<void>.delayed(Duration.zero);
          await Future<void>.delayed(Duration.zero);
        })
        .then((_) {});
  }

  Future<void> pumpFrames(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump();
    }
  }

  Uri location() => router.routeInformationProvider.value.uri;

  testWidgets('guest checkout returns to /checkout after sign-in', (
    tester,
  ) async {
    // setUp runs outside the test's fake clock. A bloc created there never
    // finishes its load during pump(), so these are created in the test.
    final cart = CartBloc(
      getCart: GetCart(cartRepository),
      setCartQuantity: SetCartQuantity(cartRepository),
      removeCartItem: RemoveCartItem(cartRepository),
      readGuestCart: ReadGuestCart(cartRepository),
      writeGuestCart: WriteGuestCart(cartRepository),
      clearGuestCart: ClearGuestCart(cartRepository),
      flushGuestWrites: FlushGuestWrites(cartRepository),
      mergeGuestCart: MergeGuestCart(cartRepository),
      getVariantsByIds: GetVariantsByIds(const _CheckoutCatalog()),
    );
    cartBloc = cart;
    final orders = OrderBloc(
      getCartTotal: GetCartTotal(orderRepository),
      placeOrder: PlaceOrder(orderRepository),
      getOrders: GetOrders(orderRepository),
      getOrderDetails: GetOrderDetails(orderRepository),
      cancelOrder: CancelOrder(orderRepository),
      createIdempotencyKey: () => 'a6400000-0000-4000-8000-000000000001',
    );
    orderBloc = orders;
    final profile = ProfileCubit(
      getProfile: GetProfile(profileRepository),
      updateProfile: UpdateProfile(profileRepository),
    );
    profileCubit = profile;
    final home = HomeProductListBloc(
      getCategories: GetCategories(const _CheckoutCatalog()),
      getProducts: GetProducts(const _CheckoutCatalog()),
    );
    homeBloc = home;
    final search = SearchProductListBloc(
      getCategories: GetCategories(const _CheckoutCatalog()),
      getProducts: GetProducts(const _CheckoutCatalog()),
    );
    searchBloc = search;

    tester.view.physicalSize = const Size(400, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
    });

    await send(tester, const AuthChangeInitial(null));
    expect(authBloc.state, const Unauthenticated());

    await tester.pumpWidget(
      RepositoryProvider<CatalogImageUrls>.value(
        value: const CatalogImageUrls('https://example.test'),
        child: MultiBlocProvider(
          providers: [
            BlocProvider<AuthBloc>.value(value: authBloc),
            BlocProvider<CartBloc>.value(value: cart),
            BlocProvider<OrderBloc>.value(value: orders),
            BlocProvider<ProfileCubit>.value(value: profile),
            BlocProvider<HomeProductListBloc>.value(value: home),
            BlocProvider<SearchProductListBloc>.value(value: search),
          ],
          child: CartAuthBinding(
            child: MaterialApp.router(
              theme: bosonTheme,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              routerConfig: router,
            ),
          ),
        ),
      ),
    );
    await pumpFrames(tester);
    expect(cart.state, isA<CartReady>());

    router.go('/cart');
    await pumpFrames(tester);

    expect(location().path, '/cart');
    expect(find.text('Proceed to checkout'), findsOneWidget);

    await tester.tap(find.text('Proceed to checkout'));
    await pumpFrames(tester);

    expect(find.byType(LoginPage), findsOneWidget);
    expect(location().path, '/login');
    expect(location().queryParameters['redirect'], '/checkout');

    await send(tester, const AuthChangeSignedIn(_alice));
    await pumpFrames(tester);

    expect(authBloc.state, const Authenticated(_alice));
    expect(location().path, '/checkout');
    expect(find.byType(CheckoutPage), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

/// Catalog rows for the guest cart line and idle shell lists.
final class _CheckoutCatalog implements CatalogRepository {
  const _CheckoutCatalog();

  @override
  Future<Result<List<Category>>> getCategories() {
    return Future.value(const Ok<List<Category>>([]));
  }

  @override
  Future<Result<List<ProductListing>>> getProducts(ProductListQuery query) {
    return Future.value(const Ok<List<ProductListing>>([]));
  }

  @override
  Future<Result<Product>> getProductDetails(String id) {
    return Future.value(const Err(NotFoundFailure()));
  }

  @override
  Future<Result<List<ProductListing>>> getListingsByIds(List<String> ids) {
    return Future.value(const Ok<List<ProductListing>>([]));
  }

  @override
  Future<Result<List<ProductVariantListing>>> getVariantsByIds(
    List<String> ids,
  ) {
    return Future.value(Ok([if (ids.contains(_listing.id)) _listing]));
  }
}
