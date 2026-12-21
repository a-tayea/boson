import 'dart:async';

import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/core/routing/product_details_entry.dart';
import 'package:boson/core/theme/boson_theme.dart';
import 'package:boson/features/auth/domain/entities/app_user.dart';
import 'package:boson/features/auth/domain/entities/auth_change.dart';
import 'package:boson/features/auth/domain/repositories/auth_repository.dart';
import 'package:boson/features/auth/domain/use_cases/auth_use_cases.dart';
import 'package:boson/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:boson/features/auth/presentation/bloc/auth_state.dart';
import 'package:boson/features/cart/domain/entities/cart_line.dart';
import 'package:boson/features/cart/domain/entities/cart_line_seed.dart';
import 'package:boson/features/cart/domain/entities/guest_cart_item.dart';
import 'package:boson/features/cart/domain/entities/guest_cart_merge_result.dart';
import 'package:boson/features/cart/domain/repositories/cart_repository.dart';
import 'package:boson/features/cart/domain/use_cases/cart_use_cases.dart';
import 'package:boson/features/cart/presentation/bloc/cart_bloc.dart';
import 'package:boson/features/cart/presentation/bloc/cart_event.dart';
import 'package:boson/features/cart/presentation/bloc/cart_state.dart';
import 'package:boson/features/catalog/domain/entities/product.dart';
import 'package:boson/features/catalog/domain/entities/product_rating.dart';
import 'package:boson/features/catalog/domain/entities/product_variant.dart';
import 'package:boson/features/catalog/domain/entities/product_variant_listing.dart';
import 'package:boson/features/catalog/domain/repositories/catalog_repository.dart';
import 'package:boson/features/catalog/domain/use_cases/catalog_use_cases.dart';
import 'package:boson/features/catalog/domain/entities/product_listing.dart';
import 'package:boson/features/catalog/presentation/catalog_image_urls.dart';
import 'package:boson/features/catalog/presentation/product_details_cubit.dart';
import 'package:boson/features/wishlist/domain/repositories/wishlist_repository.dart';
import 'package:boson/features/wishlist/domain/use_cases/wishlist_use_cases.dart';
import 'package:boson/features/wishlist/presentation/bloc/wishlist_bloc.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockCartRepository extends Mock implements CartRepository {}

class _MockCatalogRepository extends Mock implements CatalogRepository {}

class _MockWishlistRepository extends Mock implements WishlistRepository {}

const _user = AppUser(id: 'alice', email: 'alice@example.com');
const _categoryId = 'a1000000-0000-4000-8000-000000000001';
const _productId = 'a2000000-0000-4000-8000-000000000001';
const _variantId = 'a3000000-0000-4000-8000-000000000001';
const _thumbPath = 'phones/thumb.png';
const _heroPath = 'phones/hero.png';

void main() {
  setUpAll(() {
    registerFallbackValue(<String>[]);
    registerFallbackValue(<GuestCartItem>[]);
  });

  late _MockAuthRepository authRepository;
  late _MockCartRepository cartRepository;
  late _MockCatalogRepository catalogRepository;
  late StreamController<AuthChange> authChanges;
  late _MockWishlistRepository wishlistRepository;
  late AuthBloc authBloc;
  late CartBloc cartBloc;
  late WishlistBloc wishlistBloc;
  late List<GuestCartItem> guestItems;
  final cubits = <ProductDetailsCubit>[];

  setUp(() {
    authRepository = _MockAuthRepository();
    cartRepository = _MockCartRepository();
    catalogRepository = _MockCatalogRepository();
    wishlistRepository = _MockWishlistRepository();
    authChanges = StreamController<AuthChange>.broadcast();
    when(authRepository.watchAuthChanges).thenAnswer((_) => authChanges.stream);
    when(authRepository.getCurrentUser).thenAnswer((_) => const Ok(null));
    when(authRepository.signOut).thenAnswer((_) async => const Ok<void>(null));
    when(authRepository.captureSignOutFence).thenReturn(0);
    when(() => authRepository.discardRecoveryAttempt(any())).thenReturn(null);
    when(() => authRepository.signOutRecoveryIfCurrent(any()))
        .thenAnswer((_) async => const Ok(false));
    when(cartRepository.getCart)
        .thenAnswer((_) async => const Ok(<CartLine>[]));
    when(
      () => cartRepository.setQuantity(
        variantId: any(named: 'variantId'),
        quantity: any(named: 'quantity'),
      ),
    ).thenAnswer((_) async => const Ok(<CartLine>[]));
    guestItems = [];
    when(cartRepository.flushGuestWrites)
        .thenAnswer((_) async => const Ok<void>(null));
    when(cartRepository.readGuestCart)
        .thenAnswer((_) async => Ok(List<GuestCartItem>.of(guestItems)));
    when(() => cartRepository.writeGuestCart(any()))
        .thenAnswer((invocation) async {
          guestItems = List<GuestCartItem>.of(
            invocation.positionalArguments.first as List<GuestCartItem>,
          );
          return const Ok<void>(null);
        });
    when(cartRepository.clearGuestCart).thenAnswer((_) async {
      guestItems = [];
      return const Ok<void>(null);
    });
    when(() => cartRepository.mergeGuestCart(any())).thenAnswer(
      (_) async =>
          const Ok(GuestCartMergeResult(cart: [], adjusted: [], removed: [])),
    );
    when(() => catalogRepository.getVariantsByIds(any()))
        .thenAnswer((invocation) async {
          final ids = invocation.positionalArguments.first as List<String>;
          return Ok([
            for (final id in ids)
              ProductVariantListing(
                id: id,
                productId: _productId,
                productName: 'Galaxy Phone',
                color: 'Gray',
                storageOrSize: '256 GB',
                pricePiasters: 4899000,
                stock: 8,
                thumbnailPath: _thumbPath,
                imagePaths: const [_heroPath],
              ),
          ]);
        });
    when(wishlistRepository.getProductIds)
        .thenAnswer((_) async => const Ok(<String>[]));
    when(() => catalogRepository.getListingsByIds(any()))
        .thenAnswer((_) async => const Ok(<ProductListing>[]));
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
    cartBloc = CartBloc(
      getCart: GetCart(cartRepository),
      setCartQuantity: SetCartQuantity(cartRepository),
      removeCartItem: RemoveCartItem(cartRepository),
      readGuestCart: ReadGuestCart(cartRepository),
      writeGuestCart: WriteGuestCart(cartRepository),
      clearGuestCart: ClearGuestCart(cartRepository),
      flushGuestWrites: FlushGuestWrites(cartRepository),
      mergeGuestCart: MergeGuestCart(cartRepository),
      getVariantsByIds: GetVariantsByIds(catalogRepository),
    );
    wishlistBloc = WishlistBloc(
      getWishlistProductIds: GetWishlistProductIds(wishlistRepository),
      setWishlistItem: SetWishlistItem(wishlistRepository),
      getListingsByIds: GetListingsByIds(catalogRepository),
    );
  });

  tearDown(() async {
    for (final cubit in cubits) {
      if (!cubit.isClosed) {
        await cubit.close();
      }
    }
    cubits.clear();
    await cartBloc.close();
    await wishlistBloc.close();
    await authBloc.close();
    await authChanges.close();
  });

  Product catalogProduct() {
    return Product(
      id: _productId,
      categoryId: _categoryId,
      name: 'Galaxy Phone',
      description: null,
      specs: null,
      rating: const ProductRating(average: null, count: 0),
      createdAt: DateTime.utc(2026, 6, 17),
      variants: [
        ProductVariant(
          id: _variantId,
          productId: _productId,
          color: 'Gray',
          storageOrSize: '256 GB',
          pricePiasters: 4899000,
          stock: 8,
          thumbnailPath: _thumbPath,
          imagePaths: [_heroPath],
        ),
      ],
    );
  }

  Future<void> signIn(WidgetTester tester) async {
    await tester.runAsync(() async {
      authChanges.add(const AuthChangeSignedIn(_user));
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
    });
    expect(authBloc.state, const Authenticated(_user));
  }

  Future<void> loadEmptyCart(WidgetTester tester) async {
    await tester.runAsync(() async {
      cartBloc.add(const CartLoadRequested());
      await cartBloc.stream.firstWhere((state) => state is CartReady);
    });
  }

  Future<void> loadGuestCart(WidgetTester tester) async {
    await tester.runAsync(() async {
      cartBloc.add(const CartAuthChanged(isAuthenticated: false));
      await cartBloc.stream.firstWhere((state) => state is CartReady);
    });
  }

  ProductDetailsCubit createCubit() {
    when(() => catalogRepository.getProductDetails(_productId))
        .thenAnswer((_) async => Ok(catalogProduct()));
    final cubit = ProductDetailsCubit(
      GetProductDetails(catalogRepository),
      productId: _productId,
    );
    cubits.add(cubit);
    return cubit;
  }

  Future<void> pumpEntry(
    WidgetTester tester, {
    required ProductDetailsCubit cubit,
    GoRouter? router,
  }) async {
    tester.view.physicalSize = const Size(400, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final child = RepositoryProvider<CatalogImageUrls>.value(
      value: const CatalogImageUrls('https://example.test'),
      child: BlocProvider<AuthBloc>.value(
        value: authBloc,
        child: BlocProvider<WishlistBloc>.value(
          value: wishlistBloc,
          child: BlocProvider<CartBloc>.value(
            value: cartBloc,
            child: BlocProvider<ProductDetailsCubit>.value(
              value: cubit,
              child: ProductDetailsEntry(productId: _productId),
            ),
          ),
        ),
      ),
    );
    if (router != null) {
      await tester.pumpWidget(
        MaterialApp.router(
          theme: bosonTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      );
    } else {
      await tester.pumpWidget(
        MaterialApp(
          theme: bosonTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: child,
        ),
      );
    }
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('a signed-in add enqueues the variant, quantity, and seed', (
    tester,
  ) async {
    await signIn(tester);
    await loadEmptyCart(tester);
    final cubit = createCubit();
    await pumpEntry(tester, cubit: cubit);

    await tester.tap(find.byTooltip('Increase quantity'));
    await tester.pump();
    expect(find.text('2'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Add to cart'));
    await tester.pump();
    await tester.pump();

    final ready = cartBloc.state as CartReady;
    expect(ready.displayed, hasLength(1));
    expect(ready.displayed.single.variantId, _variantId);
    expect(ready.displayed.single.quantity, 2);
    expect(ready.displayed.single.thumbnailPath, _thumbPath);
    expect(ready.displayed.single.unitPricePiasters, 4899000);
    expect(ready.displayed.single.name, 'Galaxy Phone');
  });

  testWidgets('a guest add writes the guest cart and stays on the product', (
    tester,
  ) async {
    await loadGuestCart(tester);
    final cubit = createCubit();
    await pumpEntry(tester, cubit: cubit);

    await tester.tap(find.widgetWithText(FilledButton, 'Add to cart'));
    await tester.pump();
    await tester.pump();

    expect(find.text('Galaxy Phone'), findsOneWidget);
    final state = cartBloc.state as CartReady;
    expect(state.isGuest, isTrue);
    expect(state.displayed, hasLength(1));
    expect(state.displayed.single.variantId, _variantId);
    expect(state.displayed.single.quantity, 1);
    expect(guestItems, [const GuestCartItem(variantId: _variantId, qty: 1)]);
    verifyNever(
      () => cartRepository.setQuantity(
        variantId: any(named: 'variantId'),
        quantity: any(named: 'quantity'),
      ),
    );
  });

  testWidgets('a 51st distinct guest add keeps the existing lines', (
    tester,
  ) async {
    guestItems = [
      for (var i = 0; i < 50; i++)
        GuestCartItem(
          variantId:
              'a3000000-0000-4000-8000-${(i + 10).toString().padLeft(12, '0')}',
          qty: 1,
        ),
    ];
    await loadGuestCart(tester);
    final cubit = createCubit();
    await pumpEntry(tester, cubit: cubit);

    await tester.tap(find.widgetWithText(FilledButton, 'Add to cart'));
    await tester.pump();
    await tester.runAsync(() async {
      final current = cartBloc.state;
      if (current is! CartReady || !current.guestLineCapReached) {
        await cartBloc.stream.firstWhere(
          (state) => state is CartReady && state.guestLineCapReached,
        );
      }
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 750));

    final state = cartBloc.state as CartReady;
    expect(state.displayed, hasLength(50));
    expect(state.guestLineCapReached, isTrue);
    expect(find.text('Your cart already has 50 items.'), findsOneWidget);
    expect(state.persistFailed, isFalse);
    expect(guestItems, hasLength(50));
    verifyNever(() => cartRepository.writeGuestCart(any()));
  });

  testWidgets('a repeated 51st guest add shows the cap message again', (
    tester,
  ) async {
    guestItems = [
      for (var i = 0; i < 50; i++)
        GuestCartItem(
          variantId:
              'a3000000-0000-4000-8000-${(i + 10).toString().padLeft(12, '0')}',
          qty: 1,
        ),
    ];
    await loadGuestCart(tester);
    final cubit = createCubit();
    await pumpEntry(tester, cubit: cubit);

    await tester.tap(find.widgetWithText(FilledButton, 'Add to cart'));
    await tester.pump();
    await tester.runAsync(() async {
      final current = cartBloc.state;
      if (current is! CartReady || !current.guestLineCapReached) {
        await cartBloc.stream.firstWhere(
          (state) => state is CartReady && state.guestLineCapReached,
        );
      }
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 750));
    expect(find.text('Your cart already has 50 items.'), findsOneWidget);

    ScaffoldMessenger.of(tester.element(find.byType(ProductDetailsEntry)))
        .hideCurrentSnackBar();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 750));
    expect(find.text('Your cart already has 50 items.'), findsNothing);

    await tester.tap(find.widgetWithText(FilledButton, 'Add to cart'));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 750));

    final state = cartBloc.state as CartReady;
    expect(state.displayed, hasLength(50));
    expect(state.guestLineCapReached, isTrue);
    expect(find.text('Your cart already has 50 items.'), findsOneWidget);
    expect(guestItems, hasLength(50));
    verifyNever(() => cartRepository.writeGuestCart(any()));
  });

  testWidgets('an existing guest line can still increase after the cap latch', (
    tester,
  ) async {
    guestItems = [
      const GuestCartItem(variantId: _variantId, qty: 1),
      for (var i = 0; i < 49; i++)
        GuestCartItem(
          variantId:
              'a3000000-0000-4000-8000-${(i + 10).toString().padLeft(12, '0')}',
          qty: 1,
        ),
    ];
    await loadGuestCart(tester);
    await tester.runAsync(() async {
      cartBloc.add(
        CartAddRequested(
          variantId: 'a3000000-0000-4000-8000-000000000099',
          quantity: 1,
          seed: CartLineSeed(
            productId: _productId,
            unitPricePiasters: 4899000,
            name: 'Galaxy Phone',
            color: 'Gray',
            storageOrSize: '256 GB',
            thumbnailPath: _thumbPath,
            stock: 8,
          ),
        ),
      );
      await cartBloc.stream.firstWhere(
        (state) => state is CartReady && state.guestLineCapReached,
      );
    });
    final cubit = createCubit();
    await pumpEntry(tester, cubit: cubit);

    await tester.tap(find.widgetWithText(FilledButton, 'Add to cart'));
    await tester.pump();
    await tester.pump();
    await tester.runAsync(() async {
      final current = cartBloc.state;
      if (current is! CartReady ||
          current.guestLineCapReached ||
          current.displayed.every(
            (line) => line.variantId != _variantId || line.quantity != 2,
          )) {
        await cartBloc.stream.firstWhere(
          (state) =>
              state is CartReady &&
              !state.guestLineCapReached &&
              state.displayed.any(
                (line) => line.variantId == _variantId && line.quantity == 2,
              ),
        );
      }
    });
    await tester.pump();

    final state = cartBloc.state as CartReady;
    expect(find.text('Your cart already has 50 items.'), findsNothing);
    expect(state.guestLineCapReached, isFalse);
    expect(
      state.displayed
          .firstWhere((line) => line.variantId == _variantId)
          .quantity,
      2,
    );
  });

  testWidgets('leftover-clear freeze disables Add to cart', (tester) async {
    guestItems = [const GuestCartItem(variantId: _variantId, qty: 1)];
    when(cartRepository.clearGuestCart)
        .thenAnswer((_) async => const Err(UnexpectedFailure()));
    when(() => cartRepository.mergeGuestCart(any())).thenAnswer(
      (_) async => Ok(
        GuestCartMergeResult(
          cart: [
            CartLine(
              id: 'line-$_variantId',
              createdAt: DateTime.utc(2026),
              variantId: _variantId,
              productId: _productId,
              quantity: 1,
              unitPricePiasters: 4899000,
              name: 'Galaxy Phone',
              color: 'Gray',
              storageOrSize: '256 GB',
              thumbnailPath: _thumbPath,
              stock: 8,
              isAvailable: true,
              isShort: false,
            ),
          ],
          adjusted: const [],
          removed: const [],
        ),
      ),
    );
    await loadGuestCart(tester);
    await tester.runAsync(() async {
      cartBloc.add(const CartAuthChanged(isAuthenticated: true));
      await cartBloc.stream.firstWhere(
        (state) => state is CartReady && state.localClearFailed,
      );
      cartBloc.add(const CartResetRequested());
      await cartBloc.stream.firstWhere(
        (state) => state is CartReady && state.needsLocalClear,
      );
    });
    final cubit = createCubit();
    await pumpEntry(tester, cubit: cubit);

    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Add to cart'),
          )
          .onPressed,
      isNull,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Add to cart'));
    await tester.pump();
    final state = cartBloc.state as CartReady;
    expect(state.needsLocalClear, isTrue);
    expect(state.displayed.single.quantity, 1);
    expect(guestItems.single.qty, 1);
  });
}
