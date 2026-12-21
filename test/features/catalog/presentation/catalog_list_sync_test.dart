import 'dart:async';

import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/core/routing/app_router.dart';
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
  rating: ProductRating(average: 4.8, count: 128),
  minPricePiasters: 4899000,
  inStock: true,
  thumbnailPath: null,
);

void main() {
  late _RecordingCatalog catalog;
  late HomeProductListBloc bloc;
  late CartBloc cartBloc;
  late AuthBloc authBloc;
  late WishlistBloc wishlistBloc;
  late StreamController<AuthChange> authChanges;
  late GoRouter router;
  late _QuietRefresh refresh;

  setUp(() {
    catalog = _RecordingCatalog();
    refresh = _QuietRefresh();
    router = buildAppRouter(
      refreshListenable: refresh,
      readAuthState: () => const Unauthenticated(),
      requestSignOut: () {},
    );
  });

  tearDown(() async {
    router.dispose();
    await bloc.close();
    await cartBloc.close();
    await wishlistBloc.close();
    await authBloc.close();
    await authChanges.close();
    refresh.dispose();
  });

  testWidgets(
    'opening a product and coming back does not reload the category list',
    (tester) async {
      // setUp runs outside the test's fake clock. A bloc created there never
      // finishes its load during pump(), so this one is created in the test.
      bloc = HomeProductListBloc(
        getCategories: GetCategories(catalog),
        getProducts: GetProducts(catalog),
      );
      final cartRepository = _MockCartRepository();
      cartBloc = CartBloc(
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
      authChanges = StreamController<AuthChange>.broadcast();
      when(authRepository.watchAuthChanges)
          .thenAnswer((_) => authChanges.stream);
      when(authRepository.getCurrentUser).thenAnswer((_) => const Ok(null));
      when(authRepository.signOut)
          .thenAnswer((_) async => const Ok<void>(null));
      when(authRepository.captureSignOutFence).thenReturn(0);
      when(() => authRepository.discardRecoveryAttempt(any())).thenReturn(null);
      when(() => authRepository.signOutRecoveryIfCurrent(any()))
          .thenAnswer((_) async => const Ok(false));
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
      final wishlistRepository = _MockWishlistRepository();
      when(wishlistRepository.getProductIds)
          .thenAnswer((_) async => const Ok(<String>[]));
      wishlistBloc = WishlistBloc(
        getWishlistProductIds: GetWishlistProductIds(wishlistRepository),
        setWishlistItem: SetWishlistItem(wishlistRepository),
        getListingsByIds: GetListingsByIds(catalog),
      );
      await tester.pumpWidget(
        RepositoryProvider<CatalogRepository>.value(
          value: catalog,
          child: RepositoryProvider<CatalogImageUrls>.value(
            value: const CatalogImageUrls('http://10.0.2.2:54321'),
            child: BlocProvider<AuthBloc>.value(
              value: authBloc,
              child: BlocProvider<WishlistBloc>.value(
                value: wishlistBloc,
                child: BlocProvider<CartBloc>.value(
                  value: cartBloc,
                  child: BlocProvider<HomeProductListBloc>.value(
                    value: bloc,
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
      );
      await _pumpFrames(tester);

      expect(find.text(_listing.name), findsOneWidget);
      expect(catalog.productCategoryIds, [null]);
      expect(find.text('1 product'), findsNothing);

      router.go('/category/phones');
      await _pumpFrames(tester);

      expect(find.text('1 product'), findsOneWidget);
      expect(catalog.productCategoryIds, [null, _phonesId]);

      router.push('/product/$_productId');
      await _pumpFrames(tester);
      router.pop();
      await _pumpFrames(tester);

      expect(catalog.productCategoryIds, [null, _phonesId]);
      expect(find.text('1 product'), findsOneWidget);

      router.go('/');
      await _pumpFrames(tester);

      expect(catalog.productCategoryIds, [null, _phonesId, null]);
      expect(find.text(_listing.name), findsOneWidget);
      expect(find.text('1 product'), findsNothing);
    },
  );
}

Future<void> _pumpFrames(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump();
  }
}

final class _QuietRefresh extends ChangeNotifier {}

final class _RecordingCatalog implements CatalogRepository {
  final List<String?> productCategoryIds = [];

  @override
  Future<Result<List<Category>>> getCategories() {
    return Future.value(Ok([_phones]));
  }

  @override
  Future<Result<List<ProductListing>>> getProducts(ProductListQuery query) {
    productCategoryIds.add(query.categoryId);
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
