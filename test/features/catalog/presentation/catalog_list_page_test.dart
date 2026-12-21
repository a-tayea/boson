import 'dart:async';

import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/core/theme/boson_theme.dart';
import 'package:boson/features/auth/domain/entities/auth_change.dart';
import 'package:boson/features/auth/domain/repositories/auth_repository.dart';
import 'package:boson/features/auth/domain/use_cases/auth_use_cases.dart';
import 'package:boson/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:boson/features/catalog/domain/catalog_filters.dart';
import 'package:boson/features/catalog/domain/entities/category.dart';
import 'package:boson/features/catalog/domain/entities/product_listing.dart';
import 'package:boson/features/catalog/domain/entities/product_rating.dart';
import 'package:boson/features/catalog/domain/product_list_query.dart';
import 'package:boson/features/catalog/domain/repositories/catalog_repository.dart';
import 'package:boson/features/catalog/domain/use_cases/catalog_use_cases.dart';
import 'package:boson/features/catalog/presentation/bloc/home_product_list_bloc.dart';
import 'package:boson/features/catalog/presentation/bloc/product_list_event.dart';
import 'package:boson/features/catalog/presentation/bloc/search_product_list_bloc.dart';
import 'package:boson/features/catalog/presentation/catalog_image_urls.dart';
import 'package:boson/features/catalog/presentation/pages/category_page.dart';
import 'package:boson/features/catalog/presentation/pages/home_page.dart';
import 'package:boson/features/catalog/presentation/pages/search_page.dart';
import 'package:boson/features/wishlist/domain/repositories/wishlist_repository.dart';
import 'package:boson/features/wishlist/domain/use_cases/wishlist_use_cases.dart';
import 'package:boson/features/wishlist/presentation/bloc/wishlist_bloc.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';

class _MockCatalogRepository extends Mock implements CatalogRepository {}

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockWishlistRepository extends Mock implements WishlistRepository {}

const _phonesId = 'a1000000-0000-4000-8000-000000000001';
const _productId = 'a2000000-0000-4000-8000-000000000001';

final _phones = Category(
  id: _phonesId,
  name: 'Phones',
  slug: 'phones',
  createdAt: DateTime.utc(2026, 1, 1),
);

final _listing = ProductListing(
  id: _productId,
  categoryId: _phonesId,
  name: 'Galaxy S24 Ultra 5G',
  description: 'Titanium flagship.',
  createdAt: DateTime.utc(2026, 6, 17, 17),
  rating: const ProductRating(average: 4.8, count: 128),
  minPricePiasters: 4899000,
  inStock: true,
  thumbnailPath: null,
);

void main() {
  late _MockCatalogRepository catalog;
  late _MockAuthRepository authRepository;
  late _MockWishlistRepository wishlistRepository;
  late StreamController<AuthChange> authChanges;
  late AuthBloc authBloc;
  late WishlistBloc wishlistBloc;
  late HomeProductListBloc homeBloc;
  late SearchProductListBloc searchBloc;
  late int productCalls;
  var blocsReady = false;

  setUpAll(() {
    registerFallbackValue(ProductListQuery());
  });

  setUp(() {
    catalog = _MockCatalogRepository();
    authRepository = _MockAuthRepository();
    wishlistRepository = _MockWishlistRepository();
    authChanges = StreamController<AuthChange>.broadcast();
    productCalls = 0;
    when(catalog.getCategories).thenAnswer((_) async => Ok([_phones]));
    when(() => catalog.getProducts(any())).thenAnswer((_) async {
      productCalls += 1;
      return Ok([_listing]);
    });
    when(authRepository.watchAuthChanges).thenAnswer((_) => authChanges.stream);
    when(authRepository.getCurrentUser).thenAnswer((_) => const Ok(null));
    when(authRepository.signOut).thenAnswer((_) async => const Ok<void>(null));
    when(authRepository.captureSignOutFence).thenReturn(0);
    when(() => authRepository.discardRecoveryAttempt(any())).thenReturn(null);
    when(() => authRepository.signOutRecoveryIfCurrent(any()))
        .thenAnswer((_) async => const Ok(false));
    when(wishlistRepository.getProductIds)
        .thenAnswer((_) async => const Ok(<String>[]));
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
      getListingsByIds: GetListingsByIds(catalog),
    );
    blocsReady = false;
  });

  tearDown(() async {
    if (blocsReady) {
      await homeBloc.close();
      await searchBloc.close();
    }
    await wishlistBloc.close();
    await authBloc.close();
    await authChanges.close();
  });

  void createListBlocs() {
    // setUp runs outside the test's fake clock. A bloc created there never
    // finishes its load during pump(), so these are created in the test.
    homeBloc = HomeProductListBloc(
      getCategories: GetCategories(catalog),
      getProducts: GetProducts(catalog),
    );
    searchBloc = SearchProductListBloc(
      getCategories: GetCategories(catalog),
      getProducts: GetProducts(catalog),
    );
    blocsReady = true;
  }

  Future<void> pumpFrames(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump();
    }
  }

  Future<void> pumpPage(WidgetTester tester, {required String location}) async {
    tester.view.physicalSize = const Size(400, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    createListBlocs();
    final router = GoRouter(
      initialLocation: location,
      routes: [
        GoRoute(path: '/', builder: (context, state) => const HomePage()),
        GoRoute(
          path: '/category/:slug',
          builder: (context, state) => const CategoryPage(),
        ),
        GoRoute(
          path: '/search',
          builder: (context, state) => const SearchPage(),
        ),
        GoRoute(
          path: '/product/:id',
          builder: (context, state) => const Text('Product'),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      RepositoryProvider<CatalogImageUrls>.value(
        value: const CatalogImageUrls('https://example.test'),
        child: MultiBlocProvider(
          providers: [
            BlocProvider<AuthBloc>.value(value: authBloc),
            BlocProvider<WishlistBloc>.value(value: wishlistBloc),
            BlocProvider<HomeProductListBloc>.value(value: homeBloc),
            BlocProvider<SearchProductListBloc>.value(value: searchBloc),
          ],
          child: MaterialApp.router(
            theme: bosonTheme,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: router,
          ),
        ),
      ),
    );
    await pumpFrames(tester);
  }

  Future<void> pullToRefresh(WidgetTester tester) async {
    await tester.fling(
      find.descendant(
        of: find.byType(RefreshIndicator),
        matching: find.byType(Scrollable),
      ),
      const Offset(0, 400),
      1000,
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await pumpFrames(tester);
  }

  testWidgets('search with no query and no filters uses the home empty copy', (
    tester,
  ) async {
    when(() => catalog.getProducts(any())).thenAnswer((_) async {
      productCalls += 1;
      return const Ok(<ProductListing>[]);
    });
    await pumpPage(tester, location: '/search');

    expect(find.text('No products available'), findsOneWidget);
    expect(find.text('No matching products'), findsNothing);
  });

  testWidgets('search with a one character query uses the home empty copy', (
    tester,
  ) async {
    when(() => catalog.getProducts(any())).thenAnswer((_) async {
      productCalls += 1;
      return const Ok(<ProductListing>[]);
    });
    await pumpPage(tester, location: '/search');
    await tester.enterText(find.byType(TextField), 'z');
    await pumpFrames(tester);

    expect(find.text('No products available'), findsOneWidget);
    expect(find.text('No matching products'), findsNothing);
  });

  testWidgets('search with a query keeps the matching empty copy', (
    tester,
  ) async {
    when(() => catalog.getProducts(any())).thenAnswer((_) async {
      productCalls += 1;
      return const Ok(<ProductListing>[]);
    });
    await pumpPage(tester, location: '/search');
    await tester.enterText(find.byType(TextField), 'zz');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await pumpFrames(tester);

    expect(find.text('No matching products'), findsOneWidget);
    expect(find.text('No products available'), findsNothing);
  });

  testWidgets('search with filters keeps the matching empty copy', (
    tester,
  ) async {
    when(() => catalog.getProducts(any())).thenAnswer((_) async {
      productCalls += 1;
      return const Ok(<ProductListing>[]);
    });
    await pumpPage(tester, location: '/search');
    searchBloc.add(
      ProductListFiltersChanged(CatalogFilters(inStockOnly: true)),
    );
    await pumpFrames(tester);

    expect(find.text('No matching products'), findsOneWidget);
    expect(find.text('Clear filters'), findsOneWidget);
  });

  testWidgets('pull-to-refresh reloads a populated home list', (tester) async {
    await pumpPage(tester, location: '/');
    homeBloc.add(const ProductListRequested());
    await pumpFrames(tester);
    expect(find.text(_listing.name), findsOneWidget);
    final before = productCalls;

    await pullToRefresh(tester);

    expect(productCalls, greaterThan(before));
    expect(find.text(_listing.name), findsOneWidget);
  });

  testWidgets('pull-to-refresh reloads a populated category list', (
    tester,
  ) async {
    await pumpPage(tester, location: '/category/phones');
    homeBloc.add(const ProductListRequested(categorySlug: 'phones'));
    await pumpFrames(tester);
    expect(find.text(_listing.name), findsOneWidget);
    final before = productCalls;

    await pullToRefresh(tester);

    expect(productCalls, greaterThan(before));
  });

  testWidgets('pull-to-refresh reloads a populated search list', (
    tester,
  ) async {
    await pumpPage(tester, location: '/search');
    expect(find.text(_listing.name), findsOneWidget);
    final before = productCalls;

    await pullToRefresh(tester);

    expect(productCalls, greaterThan(before));
  });

  testWidgets('pull-to-refresh reloads an empty search list', (tester) async {
    when(() => catalog.getProducts(any())).thenAnswer((_) async {
      productCalls += 1;
      return const Ok(<ProductListing>[]);
    });
    await pumpPage(tester, location: '/search');
    expect(find.text('No products available'), findsOneWidget);
    expect(find.byType(RefreshIndicator), findsOneWidget);
    final before = productCalls;

    await pullToRefresh(tester);

    expect(productCalls, greaterThan(before));
    expect(find.text('No products available'), findsOneWidget);
  });

  testWidgets('pull-to-refresh reloads an empty category list', (tester) async {
    when(() => catalog.getProducts(any())).thenAnswer((_) async {
      productCalls += 1;
      return const Ok(<ProductListing>[]);
    });
    await pumpPage(tester, location: '/category/phones');
    homeBloc.add(const ProductListRequested(categorySlug: 'phones'));
    await pumpFrames(tester);
    expect(find.text('No products available'), findsOneWidget);
    expect(find.byType(RefreshIndicator), findsOneWidget);
    final before = productCalls;

    await pullToRefresh(tester);

    expect(productCalls, greaterThan(before));
    expect(find.text('No products available'), findsOneWidget);
  });

  testWidgets('pull-to-refresh reloads an empty home list', (tester) async {
    when(() => catalog.getProducts(any())).thenAnswer((_) async {
      productCalls += 1;
      return const Ok(<ProductListing>[]);
    });
    await pumpPage(tester, location: '/');
    homeBloc.add(const ProductListRequested());
    await pumpFrames(tester);
    expect(find.text('No products available'), findsOneWidget);
    expect(find.byType(RefreshIndicator), findsOneWidget);
    final before = productCalls;

    await pullToRefresh(tester);

    expect(productCalls, greaterThan(before));
    expect(find.text('No products available'), findsOneWidget);
  });

  testWidgets('refresh failure keeps the list and Retry reloads', (
    tester,
  ) async {
    await pumpPage(tester, location: '/');
    homeBloc.add(const ProductListRequested());
    await pumpFrames(tester);
    expect(find.text(_listing.name), findsOneWidget);

    when(catalog.getCategories)
        .thenAnswer((_) async => const Err(NetworkFailure()));
    await pullToRefresh(tester);

    expect(find.text(_listing.name), findsOneWidget);
    expect(find.text('Couldn\'t refresh the catalog.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    when(catalog.getCategories).thenAnswer((_) async => Ok([_phones]));
    when(() => catalog.getProducts(any())).thenAnswer((_) async {
      productCalls += 1;
      return Ok([_listing]);
    });
    final beforeRetry = productCalls;
    await tester.tap(find.text('Retry'));
    await pumpFrames(tester);

    expect(productCalls, greaterThan(beforeRetry));
    expect(find.text('Couldn\'t refresh the catalog.'), findsNothing);
    expect(find.text(_listing.name), findsOneWidget);
  });
}
