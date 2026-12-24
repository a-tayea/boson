import 'dart:async';

import 'package:boson/core/error/result.dart';
import 'package:boson/core/theme/boson_theme.dart';
import 'package:boson/features/auth/domain/entities/app_user.dart';
import 'package:boson/features/auth/domain/entities/auth_change.dart';
import 'package:boson/features/auth/domain/repositories/auth_repository.dart';
import 'package:boson/features/auth/domain/use_cases/auth_use_cases.dart';
import 'package:boson/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:boson/features/auth/presentation/bloc/auth_event.dart';
import 'package:boson/features/auth/presentation/bloc/auth_state.dart';
import 'package:boson/features/auth/presentation/widgets/auth_form_chrome.dart';
import 'package:boson/features/cart/presentation/widgets/cart_summary.dart';
import 'package:boson/features/catalog/domain/entities/product_listing.dart';
import 'package:boson/features/catalog/domain/entities/product_rating.dart';
import 'package:boson/features/catalog/domain/repositories/catalog_repository.dart';
import 'package:boson/features/catalog/domain/use_cases/catalog_use_cases.dart';
import 'package:boson/features/catalog/presentation/catalog_image_urls.dart';
import 'package:boson/features/catalog/presentation/widgets/product_card.dart';
import 'package:boson/features/orders/domain/entities/order.dart';
import 'package:boson/features/orders/domain/entities/order_item.dart';
import 'package:boson/features/orders/domain/repositories/order_repository.dart';
import 'package:boson/features/orders/domain/use_cases/order_use_cases.dart';
import 'package:boson/features/orders/presentation/bloc/order_bloc.dart';
import 'package:boson/features/orders/presentation/pages/orders_page.dart';
import 'package:boson/features/profile/domain/entities/profile.dart';
import 'package:boson/features/profile/domain/repositories/profile_repository.dart';
import 'package:boson/features/profile/domain/use_cases/profile_use_cases.dart';
import 'package:boson/features/profile/presentation/pages/profile_page.dart';
import 'package:boson/features/profile/presentation/profile_cubit.dart';
import 'package:boson/features/profile/presentation/profile_state.dart';
import 'package:boson/features/wishlist/domain/repositories/wishlist_repository.dart';
import 'package:boson/features/wishlist/domain/use_cases/wishlist_use_cases.dart';
import 'package:boson/features/wishlist/presentation/bloc/wishlist_bloc.dart';
import 'package:boson/features/wishlist/presentation/widgets/wishlist_button.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockWishlistRepository extends Mock implements WishlistRepository {}

class _MockCatalogRepository extends Mock implements CatalogRepository {}

class _MockProfileRepository extends Mock implements ProfileRepository {}

class _MockOrderRepository extends Mock implements OrderRepository {}

const _productName = 'Kettle';
const _user = AppUser(id: 'alice', email: 'alice@example.com');
const _profile = Profile(
  id: 'alice',
  fullName: 'Ada',
  phone: '+201012345678',
  addressLine: '14 El Tahrir St',
  city: 'Giza',
  area: 'Dokki',
);

final _listing = ProductListing(
  id: 'a2000000-0000-4000-8000-000000000001',
  categoryId: 'a1000000-0000-4000-8000-000000000001',
  name: _productName,
  description: 'Steel kettle.',
  createdAt: DateTime.utc(2026, 6, 17, 17),
  rating: const ProductRating(average: 4.8, count: 128),
  minPricePiasters: 4899000,
  inStock: true,
  thumbnailPath: null,
);

final _order = Order(
  id: 'a6000000-0000-4000-8000-000000000001',
  orderNumber: 1,
  status: 'pending',
  paymentMethod: 'cod',
  paymentStatus: 'pending',
  shippingFeePiasters: 5000,
  subtotalPiasters: 40000,
  totalPiasters: 45000,
  addressLine: '12 Nile St',
  city: 'Cairo',
  area: 'Zamalek',
  phoneSnapshot: '+201012345678',
  fullNameSnapshot: 'Ada Lovelace',
  createdAt: DateTime.utc(2026, 6, 17, 17),
  items: const [
    OrderItem(
      id: 'a6100000-0000-4000-8000-000000000001',
      variantId: 'a3000000-0000-4000-8000-000000000001',
      quantity: 2,
      unitPricePiasters: 20000,
      nameSnapshot: 'Order phone',
      colorSnapshot: 'Black',
      sizeSnapshot: '128 GB',
      imageSnapshot: null,
    ),
  ],
);

void main() {
  late _MockAuthRepository authRepository;
  late _MockWishlistRepository wishlistRepository;
  late _MockCatalogRepository catalogRepository;
  late _MockProfileRepository profileRepository;
  late _MockOrderRepository orderRepository;
  late StreamController<AuthChange> authChanges;
  late AuthBloc authBloc;
  late WishlistBloc wishlistBloc;
  late ProfileCubit profileCubit;
  OrderBloc? orderBloc;

  setUpAll(() {
    registerFallbackValue(<String>[]);
  });

  setUp(() {
    authRepository = _MockAuthRepository();
    wishlistRepository = _MockWishlistRepository();
    catalogRepository = _MockCatalogRepository();
    profileRepository = _MockProfileRepository();
    orderRepository = _MockOrderRepository();
    authChanges = StreamController<AuthChange>.broadcast();
    orderBloc = null;
    when(authRepository.watchAuthChanges).thenAnswer((_) => authChanges.stream);
    when(authRepository.getCurrentUser).thenAnswer((_) => const Ok(null));
    when(authRepository.signOut).thenAnswer((_) async => const Ok<void>(null));
    when(authRepository.captureSignOutFence).thenReturn(0);
    when(() => authRepository.discardRecoveryAttempt(any())).thenReturn(null);
    when(() => authRepository.signOutRecoveryIfCurrent(any()))
        .thenAnswer((_) async => const Ok(false));
    when(wishlistRepository.getProductIds)
        .thenAnswer((_) async => const Ok(<String>[]));
    when(() => catalogRepository.getListingsByIds(any()))
        .thenAnswer((_) async => const Ok(<ProductListing>[]));
    when(profileRepository.getProfile)
        .thenAnswer((_) async => const Ok(_profile));
    when(
      () => orderRepository.getOrders(
        offset: any(named: 'offset'),
        limit: any(named: 'limit'),
      ),
    ).thenAnswer((_) async => Ok([_order]));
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
    wishlistBloc = WishlistBloc(
      getWishlistProductIds: GetWishlistProductIds(wishlistRepository),
      setWishlistItem: SetWishlistItem(wishlistRepository),
      getListingsByIds: GetListingsByIds(catalogRepository),
    );
    profileCubit = ProfileCubit(
      getProfile: GetProfile(profileRepository),
      updateProfile: UpdateProfile(profileRepository),
    );
  });

  tearDown(() async {
    final current = orderBloc;
    if (current != null && !current.isClosed) {
      // Awaited close can stall after droppable cancel work in a widget test.
      unawaited(current.close());
    }
    await profileCubit.close();
    await wishlistBloc.close();
    await authBloc.close();
    await authChanges.close();
  });

  Future<void> settleAuth(WidgetTester tester) {
    return tester.runAsync(() async {
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
    });
  }

  Widget rtlApp({required Widget home}) {
    return MaterialApp(
      theme: bosonTheme,
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Directionality(textDirection: TextDirection.rtl, child: home),
    );
  }

  Widget rtlRouterApp({required GoRouter router}) {
    return MaterialApp.router(
      theme: bosonTheme,
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: router,
      builder: (context, child) {
        return Directionality(textDirection: TextDirection.rtl, child: child!);
      },
    );
  }

  Future<void> pumpCatalogRtl(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      BlocProvider<AuthBloc>.value(
        value: authBloc,
        child: BlocProvider<WishlistBloc>.value(
          value: wishlistBloc,
          child: rtlApp(
            home: Scaffold(
              body: ListView(
                children: [
                  AuthScreenHeader(
                    backLabel: 'Back to home',
                    onBack: () {},
                    title: 'Sign in',
                  ),
                  ProductCard(listing: _listing, imageUrl: null, onOpen: () {}),
                  const CartSummary(
                    subtotalPiasters: 10000,
                    checkoutEnabled: true,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> pumpProfileRtl(WidgetTester tester) async {
    when(authRepository.getCurrentUser).thenAnswer((_) => const Ok(_user));
    authBloc.add(const BootstrapTimedOut());
    await settleAuth(tester);
    expect(authBloc.state, const Authenticated(_user));
    await tester.runAsync(profileCubit.load);
    expect(profileCubit.state, const ProfileLoaded(_profile));

    tester.view.physicalSize = const Size(400, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: '/profile',
      routes: [
        GoRoute(
          path: '/profile',
          builder: (context, state) => const ProfilePage(),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      BlocProvider<AuthBloc>.value(
        value: authBloc,
        child: BlocProvider<ProfileCubit>.value(
          value: profileCubit,
          child: rtlRouterApp(router: router),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> pumpOrdersRtl(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // setUp runs outside the test's fake clock. A bloc created there never
    // finishes its load during pump(), so this one is created in the test.
    final bloc = OrderBloc(
      getCartTotal: GetCartTotal(orderRepository),
      placeOrder: PlaceOrder(orderRepository),
      getOrders: GetOrders(orderRepository),
      getOrderDetails: GetOrderDetails(orderRepository),
      cancelOrder: CancelOrder(orderRepository),
      createIdempotencyKey: () => 'a6400000-0000-4000-8000-000000000001',
    );
    orderBloc = bloc;
    final router = GoRouter(
      initialLocation: '/orders',
      routes: [
        GoRoute(
          path: '/orders',
          builder: (context, state) => const OrdersPage(),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      RepositoryProvider<CatalogImageUrls>.value(
        value: const CatalogImageUrls('https://example.test'),
        child: BlocProvider<OrderBloc>.value(
          value: bloc,
          child: rtlRouterApp(router: router),
        ),
      ),
    );
    for (var i = 0; i < 8; i++) {
      await tester.pump();
    }
    expect(find.text('View Details'), findsOneWidget);
  }

  testWidgets('forced RTL mirrors layout and directional icons', (
    tester,
  ) async {
    await pumpCatalogRtl(tester);

    final header = tester.element(find.byType(AuthScreenHeader));
    expect(Directionality.of(header), TextDirection.rtl);

    final screen = tester.getRect(find.byType(Scaffold));
    final back = tester.getCenter(find.byType(BackButtonIcon));
    expect(back.dx, greaterThan(screen.center.dx));

    final card = tester.getRect(find.byType(ProductCard));
    final heart = tester.getCenter(find.byType(WishlistButton));
    expect(heart.dx, lessThan(card.center.dx));

    final productName = tester.getRect(find.text(_productName));
    expect(
      card.right - productName.right,
      lessThan(productName.left - card.left),
    );

    _expectMirroredIcon(
      tester,
      find.descendant(
        of: find.byType(BackButtonIcon),
        matching: find.byType(Icon),
      ),
    );
    _expectMirroredIcon(tester, find.byIcon(Icons.arrow_forward));

    await pumpProfileRtl(tester);
    expect(
      Directionality.of(tester.element(find.byType(ProfilePage))),
      TextDirection.rtl,
    );
    expect(find.text('Wishlist'), findsOneWidget);
    expect(find.text('Edit profile'), findsOneWidget);
    final wishlist = tester.getRect(find.text('Wishlist'));
    final profileChevrons = find.byIcon(Icons.chevron_right);
    expect(profileChevrons, findsNWidgets(2));
    expect(
      tester.getCenter(profileChevrons.first).dx,
      lessThan(wishlist.center.dx),
    );
    _expectMirroredIcons(tester, profileChevrons);

    await pumpOrdersRtl(tester);
    expect(
      Directionality.of(tester.element(find.byType(OrdersPage))),
      TextDirection.rtl,
    );
    expect(find.text('View Details'), findsOneWidget);
    final orderChevron = find.byIcon(Icons.chevron_right);
    expect(orderChevron, findsOneWidget);
    expect(
      tester.getCenter(orderChevron).dx,
      lessThan(tester.getCenter(find.text('View Details')).dx),
    );
    _expectMirroredIcon(tester, orderChevron);
  });
}

void _expectMirroredIcons(WidgetTester tester, Finder icons) {
  final count = icons.evaluate().length;
  expect(count, greaterThan(0));
  for (var index = 0; index < count; index++) {
    _expectMirroredIcon(tester, icons.at(index));
  }
}

void _expectMirroredIcon(WidgetTester tester, Finder icon) {
  expect(icon, findsOneWidget);
  final transform = tester.widget<Transform>(
    find.descendant(of: icon, matching: find.byType(Transform)),
  );
  expect(transform.transform.storage[0], -1);
  expect(transform.alignment, Alignment.center);
}
