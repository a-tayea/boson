import 'dart:async';

import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/core/theme/boson_theme.dart';
import 'package:boson/features/cart/domain/entities/cart_line.dart';
import 'package:boson/features/cart/domain/entities/guest_cart_item.dart';
import 'package:boson/features/cart/domain/entities/guest_cart_merge_result.dart';
import 'package:boson/features/cart/domain/repositories/cart_repository.dart';
import 'package:boson/features/cart/domain/use_cases/cart_use_cases.dart';
import 'package:boson/features/cart/presentation/bloc/cart_bloc.dart';
import 'package:boson/features/cart/presentation/bloc/cart_event.dart';
import 'package:boson/features/cart/presentation/bloc/cart_state.dart';
import 'package:boson/features/catalog/domain/entities/product_variant_listing.dart';
import 'package:boson/features/catalog/domain/repositories/catalog_repository.dart';
import 'package:boson/features/catalog/domain/use_cases/catalog_use_cases.dart';
import 'package:boson/features/catalog/presentation/catalog_image_urls.dart';
import 'package:boson/features/orders/domain/entities/cart_total.dart';
import 'package:boson/features/orders/domain/repositories/order_repository.dart';
import 'package:boson/features/orders/domain/use_cases/order_use_cases.dart';
import 'package:boson/features/orders/presentation/bloc/order_bloc.dart';
import 'package:boson/features/orders/presentation/bloc/order_state.dart';
import 'package:boson/features/orders/presentation/checkout_session.dart';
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
import 'package:skeletonizer/skeletonizer.dart';

class _MockCartRepository extends Mock implements CartRepository {}

class _MockCatalogRepository extends Mock implements CatalogRepository {}

class _MockOrderRepository extends Mock implements OrderRepository {}

class _MockProfileRepository extends Mock implements ProfileRepository {}

const _phoneVariant = 'a3000000-0000-4000-8000-000000000001';
const _phoneProduct = 'a2000000-0000-4000-8000-000000000001';
const _key = 'a6400000-0000-4000-8000-000000000001';
const _preMergeTotal = CartTotal(subtotal: 10000, shipping: 5000, total: 15000);
const _mergedTotal = CartTotal(subtotal: 40000, shipping: 5000, total: 45000);
const _changedTotal = CartTotal(subtotal: 42000, shipping: 5000, total: 47000);
const _profile = Profile(
  id: 'alice',
  fullName: 'Ada',
  phone: '+201012345678',
  addressLine: '14 El Tahrir',
  city: 'Giza',
  area: 'Dokki',
);

void main() {
  late _MockCartRepository cartRepository;
  late _MockCatalogRepository catalog;
  late _MockOrderRepository orderRepository;
  late _MockProfileRepository profileRepository;
  late List<GuestCartItem> guestItems;
  late List<ProductVariantListing> listings;
  late List<CartLine> remoteLines;
  late Result<void> flushResult;
  late Result<GuestCartMergeResult>? mergeResult;
  late Completer<Result<GuestCartMergeResult>>? mergeGate;
  late Completer<Result<CartTotal>>? openingTotalGate;
  late Completer<Result<CartTotal>>? reloadTotalGate;
  late List<CartTotal> totals;
  late int totalCalls;
  late int getCartCalls;
  final cartBlocs = <CartBloc>[];
  final orderBlocs = <OrderBloc>[];
  final profileCubits = <ProfileCubit>[];

  setUpAll(() {
    registerFallbackValue(<String>[]);
    registerFallbackValue(<GuestCartItem>[]);
  });

  setUp(() {
    cartRepository = _MockCartRepository();
    catalog = _MockCatalogRepository();
    orderRepository = _MockOrderRepository();
    profileRepository = _MockProfileRepository();
    guestItems = [];
    listings = [];
    remoteLines = [_line()];
    flushResult = const Ok<void>(null);
    mergeResult = null;
    mergeGate = null;
    openingTotalGate = null;
    reloadTotalGate = null;
    totals = [_mergedTotal];
    totalCalls = 0;
    getCartCalls = 0;

    when(cartRepository.flushGuestWrites).thenAnswer((_) async => flushResult);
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
    when(() => cartRepository.mergeGuestCart(any())).thenAnswer((_) async {
      final gate = mergeGate;
      if (gate != null) {
        return gate.future;
      }
      return mergeResult ??
          Ok(
            GuestCartMergeResult(
              cart: List<CartLine>.of(remoteLines),
              adjusted: const [],
              removed: const [],
            ),
          );
    });
    when(cartRepository.getCart).thenAnswer((_) async {
      getCartCalls += 1;
      return Ok(List<CartLine>.of(remoteLines));
    });
    when(() => catalog.getVariantsByIds(any())).thenAnswer((invocation) async {
      final ids = invocation.positionalArguments.first as List<String>;
      return Ok([
        for (final listing in listings)
          if (ids.contains(listing.id)) listing,
      ]);
    });
    when(orderRepository.getCartTotal).thenAnswer((_) async {
      totalCalls += 1;
      final openingGate = openingTotalGate;
      if (openingGate != null && totalCalls == 1) {
        return openingGate.future;
      }
      final reloadGate = reloadTotalGate;
      if (reloadGate != null && totalCalls == 2) {
        return reloadGate.future;
      }
      if (totals.isEmpty) {
        return const Ok(_mergedTotal);
      }
      if (totals.length == 1) {
        return Ok(totals.first);
      }
      return Ok(totals.removeAt(0));
    });
    when(profileRepository.getProfile)
        .thenAnswer((_) async => const Ok(_profile));
  });

  tearDown(() async {
    for (final bloc in cartBlocs) {
      if (!bloc.isClosed) {
        unawaited(bloc.close());
      }
    }
    for (final bloc in orderBlocs) {
      if (!bloc.isClosed) {
        unawaited(bloc.close());
      }
    }
    for (final cubit in profileCubits) {
      if (!cubit.isClosed) {
        unawaited(cubit.close());
      }
    }
    cartBlocs.clear();
    orderBlocs.clear();
    profileCubits.clear();
  });

  CartBloc buildCartBloc() {
    final bloc = CartBloc(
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
    cartBlocs.add(bloc);
    return bloc;
  }

  OrderBloc buildOrderBloc() {
    final bloc = OrderBloc(
      getCartTotal: GetCartTotal(orderRepository),
      placeOrder: PlaceOrder(orderRepository),
      getOrders: GetOrders(orderRepository),
      getOrderDetails: GetOrderDetails(orderRepository),
      cancelOrder: CancelOrder(orderRepository),
      createIdempotencyKey: () => _key,
    );
    orderBlocs.add(bloc);
    return bloc;
  }

  Future<ProfileCubit> loadedProfile() async {
    final cubit = ProfileCubit(
      getProfile: GetProfile(profileRepository),
      updateProfile: UpdateProfile(profileRepository),
    );
    profileCubits.add(cubit);
    await cubit.load();
    return cubit;
  }

  Future<void> settleGuest(CartBloc bloc) {
    final done = bloc.stream.firstWhere(
      (state) => state is CartReady || state is CartLoadFailure,
    );
    bloc.add(const CartAuthChanged(isAuthenticated: false));
    return done.timeout(const Duration(seconds: 2));
  }

  Future<void> settleSignedIn(CartBloc bloc) {
    final done = bloc.stream.firstWhere(
      (state) => state is CartReady || state is CartLoadFailure,
    );
    bloc.add(const CartLoadRequested());
    return done.timeout(const Duration(seconds: 2));
  }

  void seedGuest(List<CartLine> lines) {
    guestItems = [
      for (final line in lines)
        GuestCartItem(variantId: line.variantId, qty: line.quantity),
    ];
    listings = [
      for (final line in lines)
        ProductVariantListing(
          id: line.variantId,
          productId: line.productId,
          productName: line.name,
          color: line.color,
          storageOrSize: line.storageOrSize,
          pricePiasters: line.unitPricePiasters,
          stock: line.stock,
          thumbnailPath: line.thumbnailPath,
          imagePaths: const [],
        ),
    ];
  }

  Future<void> pumpCheckout(
    WidgetTester tester, {
    required CartBloc cartBloc,
    required OrderBloc orderBloc,
    required ProfileCubit profileCubit,
  }) async {
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: '/checkout',
      routes: [
        GoRoute(
          path: '/checkout',
          builder: (context, state) => const CheckoutPage(),
        ),
        GoRoute(path: '/cart', builder: (context, state) => const Text('Cart')),
        GoRoute(
          path: '/order-confirmation/:id',
          builder: (context, state) => const Text('Confirmation'),
        ),
      ],
    );
    addTearDown(router.dispose);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
    });
    await tester.pumpWidget(
      RepositoryProvider<CatalogImageUrls>.value(
        value: const CatalogImageUrls('https://example.test'),
        child: MultiBlocProvider(
          providers: [
            BlocProvider<CartBloc>.value(value: cartBloc),
            BlocProvider<OrderBloc>.value(value: orderBloc),
            BlocProvider<ProfileCubit>.value(value: profileCubit),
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
    await tester.pump();
    await tester.pump();
  }

  /// Checkout text fields blink, and [Skeletonizer] shimmers, so this never
  /// uses [WidgetTester.pumpAndSettle].
  Future<void> flushCheckout(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  final skeleton = find.byWidgetPredicate((widget) => widget is Skeletonizer);

  testWidgets('a signed-in ready cart loads checkout once and can place', (
    tester,
  ) async {
    final cartBloc = buildCartBloc();
    await settleSignedIn(cartBloc);
    final orderBloc = buildOrderBloc();
    final profileCubit = await loadedProfile();

    await pumpCheckout(
      tester,
      cartBloc: cartBloc,
      orderBloc: orderBloc,
      profileCubit: profileCubit,
    );
    await flushCheckout(tester);

    expect(find.text('Checkout'), findsOneWidget);
    expect(find.text('Phone'), findsOneWidget);
    expect(find.text('Place order · 450.00 EGP'), findsOneWidget);
    expect(totalCalls, 1);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Place order · 450.00 EGP'),
          )
          .onPressed,
      isNotNull,
    );
  });

  testWidgets(
    'opening total finishing after settlement keeps skeleton until reload',
    (tester) async {
      seedGuest([_guestLine()]);
      mergeGate = Completer<Result<GuestCartMergeResult>>();
      openingTotalGate = Completer<Result<CartTotal>>();
      reloadTotalGate = Completer<Result<CartTotal>>();
      totals = [_mergedTotal];
      final cartBloc = buildCartBloc();
      await settleGuest(cartBloc);
      final syncing = cartBloc.stream
          .firstWhere((state) => state is CartReady && state.isSyncing)
          .timeout(const Duration(seconds: 2));
      cartBloc.add(const CartAuthChanged(isAuthenticated: true));
      await syncing;
      final orderBloc = buildOrderBloc();
      final profileCubit = await loadedProfile();

      final settled = cartBloc.stream.listen((state) {
        if (checkoutCartSettled(state) && !openingTotalGate!.isCompleted) {
          openingTotalGate!.complete(const Ok(_preMergeTotal));
        }
      });
      addTearDown(settled.cancel);

      await pumpCheckout(
        tester,
        cartBloc: cartBloc,
        orderBloc: orderBloc,
        profileCubit: profileCubit,
      );
      await tester.pump();
      expect(totalCalls, 1);
      expect(orderBloc.state, isA<OrderCheckoutLoading>());

      // Rebuild immediately on the opening Ready so the 150.00 EGP window is
      // visible before the queued reload emits Loading in the same turn.
      void drawCheckoutFrame() {
        final binding = tester.binding;
        binding.scheduleFrame();
        binding.handleBeginFrame(
          Duration(microseconds: binding.clock.now().microsecondsSinceEpoch),
        );
        binding.handleDrawFrame();
      }

      OrderState? openingWindowState;
      var openingWindowSkeleton = 0;
      var openingWindowPlace150 = 0;
      var openingWindowPhone = 0;
      var openingWindowPlace = 0;
      var openingWindowReloadDone = true;
      final openingWindow = Completer<void>();
      final openingWindowSeen = orderBloc.stream.listen((state) {
        if (openingWindow.isCompleted) {
          return;
        }
        if (state is! OrderCheckoutReady ||
            state.total != _preMergeTotal ||
            !checkoutCartSettled(cartBloc.state)) {
          return;
        }
        drawCheckoutFrame();
        openingWindowState = state;
        openingWindowReloadDone = reloadTotalGate!.isCompleted;
        openingWindowSkeleton = skeleton.evaluate().length;
        openingWindowPlace150 = find
            .text('Place order · 150.00 EGP')
            .evaluate()
            .length;
        openingWindowPhone = find.text('Phone').evaluate().length;
        openingWindowPlace = find
            .textContaining('Place order')
            .evaluate()
            .length;
        openingWindow.complete();
      });
      addTearDown(openingWindowSeen.cancel);

      mergeGate!.complete(
        Ok(
          GuestCartMergeResult(
            cart: [_line()],
            adjusted: const [],
            removed: const [],
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      await openingWindow.future.timeout(const Duration(seconds: 2));
      expect(checkoutCartSettled(cartBloc.state), isTrue);
      expect(openingTotalGate!.isCompleted, isTrue);
      expect(openingWindowState, isA<OrderCheckoutReady>());
      expect((openingWindowState! as OrderCheckoutReady).total, _preMergeTotal);
      expect(openingWindowReloadDone, isFalse);
      expect(openingWindowSkeleton, 1);
      expect(openingWindowPlace150, 0);
      expect(openingWindowPhone, 0);
      expect(openingWindowPlace, 0);
      expect(totalCalls, 2);

      reloadTotalGate!.complete(const Ok(_mergedTotal));
      await flushCheckout(tester);

      expect(find.text('Phone'), findsOneWidget);
      expect(find.text('Place order · 450.00 EGP'), findsOneWidget);
      expect(totalCalls, 2);

      await tester.pump();
      cartBloc.add(const CartAuthChanged(isAuthenticated: true));
      await flushCheckout(tester);
      expect(totalCalls, 2);
    },
  );

  testWidgets(
    'settlement after the opening total still reloads the total once',
    (tester) async {
      seedGuest([_guestLine()]);
      mergeGate = Completer<Result<GuestCartMergeResult>>();
      totals = [_preMergeTotal, _mergedTotal];
      final cartBloc = buildCartBloc();
      await settleGuest(cartBloc);
      final syncing = cartBloc.stream
          .firstWhere((state) => state is CartReady && state.isSyncing)
          .timeout(const Duration(seconds: 2));
      cartBloc.add(const CartAuthChanged(isAuthenticated: true));
      await syncing;
      final orderBloc = buildOrderBloc();
      final profileCubit = await loadedProfile();

      await pumpCheckout(
        tester,
        cartBloc: cartBloc,
        orderBloc: orderBloc,
        profileCubit: profileCubit,
      );
      await flushCheckout(tester);
      expect(orderBloc.state, isA<OrderCheckoutReady>());
      expect((orderBloc.state as OrderCheckoutReady).total, _preMergeTotal);
      expect(totalCalls, 1);
      expect(skeleton, findsOneWidget);

      mergeGate!.complete(
        Ok(
          GuestCartMergeResult(
            cart: [_line()],
            adjusted: const [],
            removed: const [],
          ),
        ),
      );
      await flushCheckout(tester);

      expect(find.text('Place order · 450.00 EGP'), findsOneWidget);
      expect(totalCalls, 2);

      await tester.pump();
      cartBloc.add(const CartAuthChanged(isAuthenticated: true));
      await flushCheckout(tester);
      expect(totalCalls, 2);
    },
  );

  testWidgets('checkout skeletons while merge is in flight', (tester) async {
    seedGuest([_guestLine()]);
    mergeGate = Completer<Result<GuestCartMergeResult>>();
    totals = [_preMergeTotal, _mergedTotal];
    final cartBloc = buildCartBloc();
    await settleGuest(cartBloc);
    final syncing = cartBloc.stream
        .firstWhere((state) => state is CartReady && state.isSyncing)
        .timeout(const Duration(seconds: 2));
    cartBloc.add(const CartAuthChanged(isAuthenticated: true));
    await syncing;
    final orderBloc = buildOrderBloc();
    final profileCubit = await loadedProfile();

    await pumpCheckout(
      tester,
      cartBloc: cartBloc,
      orderBloc: orderBloc,
      profileCubit: profileCubit,
    );
    await tester.pump();

    expect(skeleton, findsOneWidget);
    expect(find.text('Place order · 150.00 EGP'), findsNothing);
    expect(find.text('Phone'), findsNothing);

    mergeGate!.complete(
      Ok(
        GuestCartMergeResult(
          cart: [_line()],
          adjusted: const [],
          removed: const [],
        ),
      ),
    );
    await flushCheckout(tester);

    expect(find.text('Phone'), findsOneWidget);
    expect(find.text('Place order · 450.00 EGP'), findsOneWidget);
    expect(totalCalls, 2);
  });

  testWidgets('later rebuilds after merge do not reload the total again', (
    tester,
  ) async {
    seedGuest([_guestLine()]);
    mergeGate = Completer<Result<GuestCartMergeResult>>();
    totals = [_preMergeTotal, _mergedTotal];
    final cartBloc = buildCartBloc();
    await settleGuest(cartBloc);
    final syncing = cartBloc.stream
        .firstWhere((state) => state is CartReady && state.isSyncing)
        .timeout(const Duration(seconds: 2));
    cartBloc.add(const CartAuthChanged(isAuthenticated: true));
    await syncing;
    final orderBloc = buildOrderBloc();
    final profileCubit = await loadedProfile();

    await pumpCheckout(
      tester,
      cartBloc: cartBloc,
      orderBloc: orderBloc,
      profileCubit: profileCubit,
    );
    mergeGate!.complete(
      Ok(
        GuestCartMergeResult(
          cart: [_line()],
          adjusted: const [],
          removed: const [],
        ),
      ),
    );
    await flushCheckout(tester);
    expect(totalCalls, 2);

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    cartBloc.add(const CartAuthChanged(isAuthenticated: true));
    await flushCheckout(tester);

    expect(totalCalls, 2);
    expect(find.text('Place order · 450.00 EGP'), findsOneWidget);
  });

  testWidgets('merge failure shows Retry and keeps Place order hidden', (
    tester,
  ) async {
    seedGuest([_guestLine()]);
    mergeResult = const Err(NetworkFailure());
    totals = [_preMergeTotal, _mergedTotal];
    final cartBloc = buildCartBloc();
    await settleGuest(cartBloc);
    final orderBloc = buildOrderBloc();
    final profileCubit = await loadedProfile();

    await pumpCheckout(
      tester,
      cartBloc: cartBloc,
      orderBloc: orderBloc,
      profileCubit: profileCubit,
    );
    cartBloc.add(const CartAuthChanged(isAuthenticated: true));
    await flushCheckout(tester);

    expect(find.text("Couldn't sync your cart"), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Place order · 150.00 EGP'), findsNothing);

    mergeResult = null;
    await tester.tap(find.text('Retry'));
    await flushCheckout(tester);

    expect(find.text("Couldn't sync your cart"), findsNothing);
    expect(find.text('Place order · 450.00 EGP'), findsOneWidget);
    expect(totalCalls, 2);
  });

  testWidgets('persist-blocked auth entry shows Retry on checkout', (
    tester,
  ) async {
    seedGuest([_guestLine()]);
    flushResult = const Err(UnexpectedFailure());
    totals = [_preMergeTotal, _mergedTotal];
    final cartBloc = buildCartBloc();
    await settleGuest(cartBloc);
    final orderBloc = buildOrderBloc();
    final profileCubit = await loadedProfile();

    await pumpCheckout(
      tester,
      cartBloc: cartBloc,
      orderBloc: orderBloc,
      profileCubit: profileCubit,
    );
    cartBloc.add(const CartAuthChanged(isAuthenticated: true));
    await flushCheckout(tester);

    expect(find.text("Couldn't save your cart."), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.textContaining('Place order'), findsNothing);

    flushResult = const Ok<void>(null);
    await tester.tap(find.text('Retry'));
    await flushCheckout(tester);

    expect(find.text("Couldn't save your cart."), findsNothing);
    expect(find.text('Place order · 450.00 EGP'), findsOneWidget);
    expect(totalCalls, 2);
  });

  testWidgets('an empty guest cart loads checkout after flush', (tester) async {
    remoteLines = [_line()];
    totals = [_mergedTotal];
    final cartBloc = buildCartBloc();
    await settleGuest(cartBloc);
    final settled = cartBloc.stream
        .firstWhere(
          (state) => state is CartReady && !state.isGuest && !state.isSyncing,
        )
        .timeout(const Duration(seconds: 2));
    cartBloc.add(const CartAuthChanged(isAuthenticated: true));
    await settled;
    final orderBloc = buildOrderBloc();
    final profileCubit = await loadedProfile();

    await pumpCheckout(
      tester,
      cartBloc: cartBloc,
      orderBloc: orderBloc,
      profileCubit: profileCubit,
    );
    await flushCheckout(tester);

    expect(find.text('Phone'), findsOneWidget);
    expect(find.text('Place order · 450.00 EGP'), findsOneWidget);
    expect(totalCalls, 1);
  });

  testWidgets('price change reloads the total once through the cart refetch', (
    tester,
  ) async {
    totals = [_mergedTotal, _changedTotal];
    when(
      () => orderRepository.placeOrder(
        expectedTotalPiasters: any(named: 'expectedTotalPiasters'),
        idempotencyKey: any(named: 'idempotencyKey'),
      ),
    ).thenAnswer((_) async => const Err(PriceChangedFailure()));
    final cartBloc = buildCartBloc();
    await settleSignedIn(cartBloc);
    final orderBloc = buildOrderBloc();
    final profileCubit = await loadedProfile();

    await pumpCheckout(
      tester,
      cartBloc: cartBloc,
      orderBloc: orderBloc,
      profileCubit: profileCubit,
    );
    await flushCheckout(tester);
    expect(totalCalls, 1);

    await tester.tap(find.text('Place order · 450.00 EGP'));
    await flushCheckout(tester);

    expect(find.text('Price updated before placement'), findsOneWidget);
    expect(find.text('Place order · 470.00 EGP'), findsOneWidget);
    expect(totalCalls, 2);
    expect(getCartCalls, 2);
  });

  testWidgets('stock failure refetches the cart without a second total', (
    tester,
  ) async {
    when(
      () => orderRepository.placeOrder(
        expectedTotalPiasters: any(named: 'expectedTotalPiasters'),
        idempotencyKey: any(named: 'idempotencyKey'),
      ),
    ).thenAnswer((_) async => const Err(StockFailure()));
    final cartBloc = buildCartBloc();
    await settleSignedIn(cartBloc);
    final orderBloc = buildOrderBloc();
    final profileCubit = await loadedProfile();

    await pumpCheckout(
      tester,
      cartBloc: cartBloc,
      orderBloc: orderBloc,
      profileCubit: profileCubit,
    );
    await flushCheckout(tester);
    expect(totalCalls, 1);
    final cartLoads = getCartCalls;

    await tester.tap(find.text('Place order · 450.00 EGP'));
    await flushCheckout(tester);

    expect(totalCalls, 1);
    expect(getCartCalls, cartLoads + 1);
  });

  testWidgets('uncertain retry stays available after a lost response', (
    tester,
  ) async {
    totals = [_mergedTotal, _mergedTotal];
    when(
      () => orderRepository.placeOrder(
        expectedTotalPiasters: any(named: 'expectedTotalPiasters'),
        idempotencyKey: any(named: 'idempotencyKey'),
      ),
    ).thenAnswer((_) async => const Err(NetworkFailure()));
    final cartBloc = buildCartBloc();
    await settleSignedIn(cartBloc);
    final orderBloc = buildOrderBloc();
    final profileCubit = await loadedProfile();

    await pumpCheckout(
      tester,
      cartBloc: cartBloc,
      orderBloc: orderBloc,
      profileCubit: profileCubit,
    );
    await flushCheckout(tester);
    expect(totalCalls, 1);

    await tester.tap(find.text('Place order · 450.00 EGP'));
    await flushCheckout(tester);

    expect(find.text('Verifying your order status…'), findsOneWidget);
    expect(find.text('Try placing again'), findsOneWidget);
    expect(totalCalls, 2);
    expect(getCartCalls, 2);
  });

  testWidgets(
    'an empty cart shows a dedicated empty state and can go to cart',
    (tester) async {
      remoteLines = [];
      final cartBloc = buildCartBloc();
      await settleSignedIn(cartBloc);
      final orderBloc = buildOrderBloc();
      final profileCubit = await loadedProfile();

      await pumpCheckout(
        tester,
        cartBloc: cartBloc,
        orderBloc: orderBloc,
        profileCubit: profileCubit,
      );
      await flushCheckout(tester);

      expect(find.text('Your cart is empty'), findsOneWidget);
      expect(find.text('Back to cart'), findsOneWidget);
      expect(find.textContaining('Place order'), findsNothing);
      expect(find.text('Contact & delivery'), findsNothing);

      await tester.tap(find.text('Back to cart'));
      await flushCheckout(tester);

      expect(find.text('Cart'), findsOneWidget);
    },
  );

  testWidgets('uncertain retry stays available when the cart is emptied', (
    tester,
  ) async {
    totals = [_mergedTotal, _mergedTotal];
    when(
      () => orderRepository.placeOrder(
        expectedTotalPiasters: any(named: 'expectedTotalPiasters'),
        idempotencyKey: any(named: 'idempotencyKey'),
      ),
    ).thenAnswer((_) async => const Err(NetworkFailure()));
    final cartBloc = buildCartBloc();
    await settleSignedIn(cartBloc);
    final orderBloc = buildOrderBloc();
    final profileCubit = await loadedProfile();

    await pumpCheckout(
      tester,
      cartBloc: cartBloc,
      orderBloc: orderBloc,
      profileCubit: profileCubit,
    );
    await flushCheckout(tester);

    remoteLines = [];
    await tester.tap(find.text('Place order · 450.00 EGP'));
    await flushCheckout(tester);

    expect(find.text('Your cart is empty'), findsOneWidget);
    expect(find.text('Try placing again'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Place order · 450.00 EGP'),
          )
          .onPressed,
      isNull,
    );
  });
}

CartLine _guestLine({int quantity = 1}) {
  return CartLine(
    id: '',
    createdAt: DateTime.utc(0),
    variantId: _phoneVariant,
    productId: _phoneProduct,
    quantity: quantity,
    unitPricePiasters: 10000,
    name: 'Phone',
    color: 'Titanium Gray',
    storageOrSize: '256 GB',
    thumbnailPath: null,
    stock: 8,
    isAvailable: true,
    isShort: false,
  );
}

CartLine _line({int quantity = 1, int unitPricePiasters = 10000}) {
  return CartLine(
    id: 'line-$_phoneVariant',
    createdAt: DateTime.utc(2026),
    variantId: _phoneVariant,
    productId: _phoneProduct,
    quantity: quantity,
    unitPricePiasters: unitPricePiasters,
    name: 'Phone',
    color: 'Titanium Gray',
    storageOrSize: '256 GB',
    thumbnailPath: null,
    stock: 8,
    isAvailable: true,
    isShort: false,
  );
}
