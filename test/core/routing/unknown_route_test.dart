import 'dart:async';

import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/core/routing/app_router.dart';
import 'package:boson/core/routing/unknown_route_page.dart';
import 'package:boson/core/theme/boson_theme.dart';
import 'package:boson/features/auth/domain/entities/auth_change.dart';
import 'package:boson/features/auth/domain/repositories/auth_repository.dart';
import 'package:boson/features/auth/domain/use_cases/auth_use_cases.dart';
import 'package:boson/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:boson/features/auth/presentation/bloc/auth_state.dart';
import 'package:boson/features/cart/domain/repositories/cart_repository.dart';
import 'package:boson/features/cart/domain/use_cases/cart_use_cases.dart';
import 'package:boson/features/cart/presentation/bloc/cart_bloc.dart';
import 'package:boson/features/catalog/domain/entities/category.dart';
import 'package:boson/features/catalog/domain/entities/product.dart';
import 'package:boson/features/catalog/domain/entities/product_listing.dart';
import 'package:boson/features/catalog/domain/entities/product_rating.dart';
import 'package:boson/features/catalog/domain/entities/product_variant_listing.dart';
import 'package:boson/features/catalog/domain/product_list_query.dart';
import 'package:boson/features/catalog/domain/repositories/catalog_repository.dart';
import 'package:boson/features/catalog/domain/use_cases/catalog_use_cases.dart';
import 'package:boson/features/catalog/presentation/bloc/home_product_list_bloc.dart';
import 'package:boson/features/catalog/presentation/bloc/search_product_list_bloc.dart';
import 'package:boson/features/catalog/presentation/catalog_image_urls.dart';
import 'package:boson/features/wishlist/domain/repositories/wishlist_repository.dart';
import 'package:boson/features/wishlist/domain/use_cases/wishlist_use_cases.dart';
import 'package:boson/features/wishlist/presentation/bloc/wishlist_bloc.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';

class _MockCartRepository extends Mock implements CartRepository {}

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
  testWidgets('unknown path shows the missing page and can go home', (
    tester,
  ) async {
    final app = await _pumpApp(tester);
    addTearDown(app.dispose);

    app.router.go('/missing');
    await _pumpFrames(tester);

    expect(find.byType(UnknownRoutePage), findsOneWidget);
    expect(find.text('This page is not available'), findsOneWidget);
    expect(find.text('Back to Home'), findsOneWidget);

    await tester.tap(find.text('Back to Home'));
    await _pumpFrames(tester);

    expect(find.text('This page is not available'), findsNothing);
    expect(find.text(_listing.name), findsOneWidget);
  });

  testWidgets('login-callback is not the unknown-route page', (tester) async {
    final app = await _pumpApp(tester);
    addTearDown(app.dispose);

    app.router.go('/login-callback');
    await _pumpFrames(tester);

    expect(find.byType(UnknownRoutePage), findsNothing);
    expect(find.text('This page is not available'), findsNothing);
  });
}

Future<_AppHarness> _pumpApp(WidgetTester tester) async {
  final catalog = _StubCatalog();
  final refresh = _QuietRefresh();
  final router = buildAppRouter(
    refreshListenable: refresh,
    readAuthState: () => const Unauthenticated(),
    requestSignOut: () {},
  );
  // setUp would run outside the test clock. These blocs are created here so
  // their loads can finish during pump().
  final homeBloc = HomeProductListBloc(
    getCategories: GetCategories(catalog),
    getProducts: GetProducts(catalog),
  );
  final searchBloc = SearchProductListBloc(
    getCategories: GetCategories(catalog),
    getProducts: GetProducts(catalog),
  );
  final cartRepository = _MockCartRepository();
  final cartBloc = CartBloc(
    getCart: GetCart(cartRepository),
    setCartQuantity: SetCartQuantity(cartRepository),
    removeCartItem: RemoveCartItem(cartRepository),
    readGuestCart: ReadGuestCart(cartRepository),
    writeGuestCart: WriteGuestCart(cartRepository),
    clearGuestCart: ClearGuestCart(cartRepository),
    flushGuestWrites: FlushGuestWrites(cartRepository),
    mergeGuestCart: MergeGuestCart(cartRepository),
    getVariantsByIds: GetVariantsByIds(catalog),
  );
  final authRepository = _MockAuthRepository();
  final authChanges = StreamController<AuthChange>.broadcast();
  when(authRepository.watchAuthChanges).thenAnswer((_) => authChanges.stream);
  when(authRepository.getCurrentUser).thenAnswer((_) => const Ok(null));
  when(authRepository.signOut).thenAnswer((_) async => const Ok<void>(null));
  when(authRepository.captureSignOutFence).thenReturn(0);
  when(() => authRepository.discardRecoveryAttempt(any())).thenReturn(null);
  when(() => authRepository.signOutRecoveryIfCurrent(any()))
      .thenAnswer((_) async => const Ok(false));
  final authBloc = AuthBloc(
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
  final wishlistRepository = _MockWishlistRepository();
  when(wishlistRepository.getProductIds)
      .thenAnswer((_) async => const Ok(<String>[]));
  final wishlistBloc = WishlistBloc(
    getWishlistProductIds: GetWishlistProductIds(wishlistRepository),
    setWishlistItem: SetWishlistItem(wishlistRepository),
    getListingsByIds: GetListingsByIds(catalog),
  );

  await tester.pumpWidget(
    RepositoryProvider<CatalogRepository>.value(
      value: catalog,
      child: RepositoryProvider<CatalogImageUrls>.value(
        value: const CatalogImageUrls('https://example.test'),
        child: BlocProvider<AuthBloc>.value(
          value: authBloc,
          child: BlocProvider<WishlistBloc>.value(
            value: wishlistBloc,
            child: BlocProvider<CartBloc>.value(
              value: cartBloc,
              child: BlocProvider<HomeProductListBloc>.value(
                value: homeBloc,
                child: BlocProvider<SearchProductListBloc>.value(
                  value: searchBloc,
                  child: MaterialApp.router(
                    theme: bosonTheme,
                    localizationsDelegates:
                        AppLocalizations.localizationsDelegates,
                    supportedLocales: AppLocalizations.supportedLocales,
                    routerConfig: router,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await _pumpFrames(tester);
  return _AppHarness(
    router: router,
    refresh: refresh,
    homeBloc: homeBloc,
    searchBloc: searchBloc,
    cartBloc: cartBloc,
    authBloc: authBloc,
    wishlistBloc: wishlistBloc,
    authChanges: authChanges,
  );
}

Future<void> _pumpFrames(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump();
  }
}

final class _QuietRefresh extends ChangeNotifier {}

final class _AppHarness {
  _AppHarness({
    required this.router,
    required this.refresh,
    required this.homeBloc,
    required this.searchBloc,
    required this.cartBloc,
    required this.authBloc,
    required this.wishlistBloc,
    required this.authChanges,
  });

  final GoRouter router;
  final _QuietRefresh refresh;
  final HomeProductListBloc homeBloc;
  final SearchProductListBloc searchBloc;
  final CartBloc cartBloc;
  final AuthBloc authBloc;
  final WishlistBloc wishlistBloc;
  final StreamController<AuthChange> authChanges;

  Future<void> dispose() async {
    router.dispose();
    refresh.dispose();
    await homeBloc.close();
    await searchBloc.close();
    await cartBloc.close();
    await wishlistBloc.close();
    await authBloc.close();
    await authChanges.close();
  }
}

final class _StubCatalog implements CatalogRepository {
  @override
  Future<Result<List<Category>>> getCategories() {
    return Future.value(Ok([_phones]));
  }

  @override
  Future<Result<List<ProductListing>>> getProducts(ProductListQuery query) {
    return Future.value(Ok([_listing]));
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
    return Future.value(const Ok<List<ProductVariantListing>>([]));
  }
}
