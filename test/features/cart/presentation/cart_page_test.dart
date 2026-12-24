import 'dart:async';

import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/core/routing/app_shell.dart';
import 'package:boson/core/theme/boson_theme.dart';
import 'package:boson/features/cart/domain/entities/cart_line.dart';
import 'package:boson/features/cart/domain/entities/cart_line_seed.dart';
import 'package:boson/features/cart/domain/entities/guest_cart_item.dart';
import 'package:boson/features/cart/domain/entities/guest_cart_merge_result.dart';
import 'package:boson/features/cart/domain/repositories/cart_repository.dart';
import 'package:boson/features/cart/domain/use_cases/cart_use_cases.dart';
import 'package:boson/features/cart/presentation/bloc/cart_bloc.dart';
import 'package:boson/features/cart/presentation/bloc/cart_event.dart';
import 'package:boson/features/cart/presentation/bloc/cart_state.dart';
import 'package:boson/features/cart/presentation/pages/cart_page.dart';
import 'package:boson/features/catalog/domain/entities/product_variant_listing.dart';
import 'package:boson/features/catalog/domain/repositories/catalog_repository.dart';
import 'package:boson/features/catalog/domain/use_cases/catalog_use_cases.dart';
import 'package:boson/features/catalog/presentation/catalog_image_urls.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:skeletonizer/skeletonizer.dart';

class _MockCartRepository extends Mock implements CartRepository {}

class _MockCatalogRepository extends Mock implements CatalogRepository {}

const _phoneVariant = 'a3000000-0000-4000-8000-000000000001';
const _phoneProduct = 'a2000000-0000-4000-8000-000000000001';
const _tabletVariant = 'a3000000-0000-4000-8000-000000000002';
const _tabletProduct = 'a2000000-0000-4000-8000-000000000002';
const _oldVariant = 'a3000000-0000-4000-8000-000000000003';
const _oldProduct = 'a2000000-0000-4000-8000-000000000003';

void main() {
  late _MockCartRepository repository;
  late _MockCatalogRepository catalog;
  late List<GuestCartItem> guestItems;
  late List<ProductVariantListing> listings;
  late Result<void> writeResult;
  late Result<void> clearResult;
  late Result<GuestCartMergeResult>? mergeResult;
  late Completer<Result<GuestCartMergeResult>>? mergeGate;
  final blocs = <CartBloc>[];

  setUpAll(() {
    registerFallbackValue(<String>[]);
    registerFallbackValue(<GuestCartItem>[]);
  });

  setUp(() {
    repository = _MockCartRepository();
    catalog = _MockCatalogRepository();
    guestItems = [];
    listings = [];
    writeResult = const Ok<void>(null);
    clearResult = const Ok<void>(null);
    mergeResult = null;
    mergeGate = null;
    when(repository.flushGuestWrites)
        .thenAnswer((_) async => const Ok<void>(null));
    when(repository.readGuestCart)
        .thenAnswer((_) async => Ok(List<GuestCartItem>.of(guestItems)));
    when(() => repository.writeGuestCart(any())).thenAnswer((invocation) async {
      if (writeResult is Ok<void>) {
        guestItems = List<GuestCartItem>.of(
          invocation.positionalArguments.first as List<GuestCartItem>,
        );
      }
      return writeResult;
    });
    when(repository.clearGuestCart).thenAnswer((_) async {
      if (clearResult is Ok<void>) {
        guestItems = [];
      }
      return clearResult;
    });
    when(() => repository.mergeGuestCart(any())).thenAnswer((_) async {
      final gate = mergeGate;
      if (gate != null) {
        return gate.future;
      }
      return mergeResult ??
          const Ok(GuestCartMergeResult(cart: [], adjusted: [], removed: []));
    });
    when(() => catalog.getVariantsByIds(any())).thenAnswer((invocation) async {
      final ids = invocation.positionalArguments.first as List<String>;
      return Ok([
        for (final listing in listings)
          if (ids.contains(listing.id)) listing,
      ]);
    });
  });

  tearDown(() async {
    for (final bloc in blocs) {
      if (!bloc.isClosed) {
        await bloc.close();
      }
    }
    blocs.clear();
  });

  CartBloc buildBloc() {
    final bloc = CartBloc(
      getCart: GetCart(repository),
      setCartQuantity: SetCartQuantity(repository),
      removeCartItem: RemoveCartItem(repository),
      readGuestCart: ReadGuestCart(repository),
      writeGuestCart: WriteGuestCart(repository),
      clearGuestCart: ClearGuestCart(repository),
      flushGuestWrites: FlushGuestWrites(repository),
      mergeGuestCart: MergeGuestCart(repository),
      getVariantsByIds: GetVariantsByIds(catalog),
    );
    blocs.add(bloc);
    return bloc;
  }

  void stubLoad(List<CartLine> lines) {
    when(() => repository.getCart()).thenAnswer((_) async => Ok(lines));
  }

  Future<void> settleLoad(CartBloc bloc) {
    final done = bloc.stream.firstWhere(
      (state) => state is CartReady || state is CartLoadFailure,
    );
    bloc.add(const CartLoadRequested());
    return done;
  }

  Future<void> settleGuest(CartBloc bloc) {
    final done = bloc.stream.firstWhere(
      (state) => state is CartReady || state is CartLoadFailure,
    );
    bloc.add(const CartAuthChanged(isAuthenticated: false));
    return done;
  }

  ProductVariantListing listingFor(CartLine line) {
    return ProductVariantListing(
      id: line.variantId,
      productId: line.productId,
      productName: line.name,
      color: line.color,
      storageOrSize: line.storageOrSize,
      pricePiasters: line.unitPricePiasters,
      stock: line.stock,
      thumbnailPath: line.thumbnailPath,
      imagePaths: const [],
    );
  }

  void seedGuest(List<CartLine> lines) {
    guestItems = [
      for (final line in lines)
        GuestCartItem(variantId: line.variantId, qty: line.quantity),
    ];
    listings = [for (final line in lines) listingFor(line)];
  }

  Future<void> pumpCart(WidgetTester tester, CartBloc bloc) async {
    tester.view.physicalSize = const Size(400, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: '/cart',
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => const Text('Home marker'),
        ),
        GoRoute(path: '/cart', builder: (context, state) => const CartPage()),
        GoRoute(
          path: '/checkout',
          builder: (context, state) => const Text('Checkout marker'),
        ),
        GoRoute(
          path: '/product/:id',
          builder: (context, state) {
            return Text('Product ${state.pathParameters['id']}');
          },
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      RepositoryProvider<CatalogImageUrls>.value(
        value: const CatalogImageUrls('https://example.test'),
        child: BlocProvider.value(
          value: bloc,
          child: MaterialApp.router(
            theme: bosonTheme,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: router,
          ),
        ),
      ),
    );
    // The first frame is the router settling. The page is on the next one.
    await tester.pump();
  }

  Future<void> pumpShell(WidgetTester tester, CartBloc bloc) {
    tester.view.physicalSize = const Size(800, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (context, state, shell) {
            return AppShell(navigationShell: shell);
          },
          branches: [
            for (final path in const [
              '/',
              '/search',
              '/cart',
              '/orders',
              '/profile',
            ])
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: path,
                    builder: (context, state) => const SizedBox.shrink(),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    return tester.pumpWidget(
      BlocProvider.value(
        value: bloc,
        child: MaterialApp.router(
          theme: bosonTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      ),
    );
  }

  /// [Skeletonizer] is abstract. The built widget is a subclass.
  final skeleton = find.byWidgetPredicate((widget) => widget is Skeletonizer);

  IconButton iconButton(WidgetTester tester, String tooltip) {
    return tester.widget<IconButton>(
      find.ancestor(
        of: find.byTooltip(tooltip),
        matching: find.byType(IconButton),
      ),
    );
  }

  testWidgets('a loading cart shows the skeleton and not the empty title', (
    tester,
  ) async {
    final gate = Completer<Result<List<CartLine>>>();
    when(() => repository.getCart()).thenAnswer((_) => gate.future);
    final bloc = buildBloc();

    await pumpCart(tester, bloc);
    expect(skeleton, findsOneWidget);
    expect(find.text('Your cart is empty'), findsNothing);

    bloc.add(const CartLoadRequested());
    await tester.pump();
    expect(bloc.state, isA<CartLoading>());
    expect(skeleton, findsOneWidget);
    expect(find.text('Your cart is empty'), findsNothing);

    gate.complete(const Ok([]));
    await tester.pump();
  });

  testWidgets('an empty cart offers continue shopping to home', (tester) async {
    stubLoad(const []);
    final bloc = buildBloc();
    await settleLoad(bloc);
    await pumpCart(tester, bloc);
    await tester.pumpAndSettle();

    expect(find.text('Your cart is empty'), findsOneWidget);
    expect(
      find.text(
        'Explore phones, tablets, and appliances to add items to your cart.',
      ),
      findsOneWidget,
    );
    expect(find.text('0 items'), findsOneWidget);
    expect(find.text('Proceed to checkout'), findsNothing);

    await tester.tap(find.text('Continue shopping'));
    await tester.pumpAndSettle();

    expect(find.text('Home marker'), findsOneWidget);
  });

  testWidgets('an available line can change quantity and open its product', (
    tester,
  ) async {
    final phone = _line();
    stubLoad([phone]);
    when(() => repository.setQuantity(variantId: _phoneVariant, quantity: 2))
        .thenAnswer((_) async => Ok([_line(quantity: 2)]));
    final bloc = buildBloc();
    await settleLoad(bloc);
    await pumpCart(tester, bloc);
    await tester.pumpAndSettle();

    expect(find.text('Titanium Gray · 256 GB'), findsOneWidget);
    expect(find.text('In stock'), findsOneWidget);
    expect(find.text('100.00 EGP'), findsWidgets);
    expect(iconButton(tester, 'Decrease quantity').onPressed, isNull);
    expect(iconButton(tester, 'Increase quantity').onPressed, isNotNull);

    await tester.tap(find.byTooltip('Increase quantity'));
    await tester.pumpAndSettle();
    verify(() => repository.setQuantity(variantId: _phoneVariant, quantity: 2))
        .called(1);

    await tester.tap(find.text('Phone'));
    await tester.pumpAndSettle();
    expect(find.text('Product $_phoneProduct'), findsOneWidget);
  });

  testWidgets('an unavailable line can be removed and does not open', (
    tester,
  ) async {
    stubLoad([
      _line(
        variantId: _oldVariant,
        productId: _oldProduct,
        name: 'Old phone',
        stock: 0,
        isAvailable: false,
      ),
    ]);
    when(() => repository.removeItem(variantId: _oldVariant))
        .thenAnswer((_) async => const Ok([]));
    final bloc = buildBloc();
    await settleLoad(bloc);
    await pumpCart(tester, bloc);
    await tester.pumpAndSettle();

    expect(find.text('Unavailable'), findsOneWidget);
    expect(find.text('Out of stock'), findsNothing);
    expect(find.byTooltip('Increase quantity'), findsNothing);
    expect(find.byTooltip('Decrease quantity'), findsNothing);

    await tester.tap(find.text('Old phone'));
    await tester.pumpAndSettle();
    expect(find.text('Product $_oldProduct'), findsNothing);
    expect(find.text('Unavailable'), findsOneWidget);

    await tester.tap(find.byTooltip('Remove Old phone'));
    await tester.pumpAndSettle();
    verify(() => repository.removeItem(variantId: _oldVariant)).called(1);
  });

  testWidgets('remove exposes a semantics label for the line', (tester) async {
    stubLoad([_line()]);
    when(() => repository.removeItem(variantId: _phoneVariant))
        .thenAnswer((_) async => const Ok([]));
    final bloc = buildBloc();
    await settleLoad(bloc);
    await pumpCart(tester, bloc);
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('Remove Phone'), findsOneWidget);
    expect(find.byTooltip('Remove Phone'), findsOneWidget);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Remove Phone')),
      matchesSemantics(
        isButton: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
        label: 'Remove Phone',
      ),
    );

    tester.semantics.tap(find.semantics.byLabel('Remove Phone'));
    await tester.pumpAndSettle();
    verify(() => repository.removeItem(variantId: _phoneVariant)).called(1);
  });

  testWidgets('a short line can decrease and cannot increase', (tester) async {
    stubLoad([
      _line(
        variantId: _tabletVariant,
        productId: _tabletProduct,
        name: 'Tablet',
        quantity: 5,
        stock: 3,
      ),
    ]);
    final bloc = buildBloc();
    await settleLoad(bloc);
    await pumpCart(tester, bloc);
    await tester.pumpAndSettle();

    expect(find.text('Only 3 left'), findsOneWidget);
    expect(iconButton(tester, 'Decrease quantity').onPressed, isNotNull);
    expect(iconButton(tester, 'Increase quantity').onPressed, isNull);
  });

  testWidgets('a failed load can be retried', (tester) async {
    final results = <Result<List<CartLine>>>[
      const Err(NetworkFailure()),
      Ok([_line()]),
    ];
    var index = 0;
    when(() => repository.getCart()).thenAnswer((_) async {
      final result = results[index];
      index += 1;
      return result;
    });
    final bloc = buildBloc();
    await settleLoad(bloc);
    await pumpCart(tester, bloc);
    await tester.pumpAndSettle();

    expect(find.text('Could not load your cart'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Your cart is empty'), findsNothing);

    await tester.tap(find.text('Retry'));
    await tester.pump();
    await tester.pump();

    expect(find.text('Phone'), findsOneWidget);
    expect(find.text('Could not load your cart'), findsNothing);
    verify(() => repository.getCart()).called(2);
  });

  testWidgets('the subtotal includes every displayed line', (tester) async {
    stubLoad([
      _line(quantity: 2),
      _line(
        variantId: _tabletVariant,
        productId: _tabletProduct,
        name: 'Tablet',
        quantity: 5,
        unitPricePiasters: 3000,
        stock: 3,
      ),
      _line(
        variantId: _oldVariant,
        productId: _oldProduct,
        name: 'Old phone',
        quantity: 1,
        unitPricePiasters: 5000,
        stock: 0,
        isAvailable: false,
      ),
    ]);
    final bloc = buildBloc();
    await settleLoad(bloc);
    await pumpCart(tester, bloc);
    await tester.pumpAndSettle();

    expect(find.text('8 items'), findsOneWidget);
    expect(find.text('Estimated subtotal'), findsOneWidget);
    expect(find.text('400.00 EGP'), findsOneWidget);
    expect(
      find.text(
        'Estimate only. Shipping and the final payable total are calculated at checkout.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('proceed to checkout opens the checkout placeholder', (
    tester,
  ) async {
    stubLoad([_line()]);
    final bloc = buildBloc();
    await settleLoad(bloc);
    await pumpCart(tester, bloc);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Proceed to checkout'));
    await tester.pumpAndSettle();

    expect(find.text('Checkout marker'), findsOneWidget);
  });

  testWidgets('a cart waiting to reconcile disables edits and checkout', (
    tester,
  ) async {
    final results = <Result<List<CartLine>>>[
      Ok([_line()]),
      const Err(NetworkFailure()),
    ];
    var index = 0;
    when(() => repository.getCart()).thenAnswer((_) async {
      final result = results[index];
      index += 1;
      return result;
    });
    when(() => repository.setQuantity(variantId: _phoneVariant, quantity: 2))
        .thenAnswer((_) async => const Err(NetworkFailure()));
    final bloc = buildBloc();
    await settleLoad(bloc);
    await pumpCart(tester, bloc);
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Increase quantity'));
    await tester.pumpAndSettle();

    expect(bloc.state, isA<CartReady>());
    final ready = bloc.state as CartReady;
    expect(ready.awaitingReconciliation, isTrue);
    expect(find.text('Could not refresh your cart.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Phone'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Proceed to checkout'),
          )
          .onPressed,
      isNull,
    );
    expect(iconButton(tester, 'Increase quantity').onPressed, isNull);
    expect(iconButton(tester, 'Decrease quantity').onPressed, isNull);
    expect(iconButton(tester, 'Remove Phone').onPressed, isNull);
    expect(find.bySemanticsLabel('Remove Phone'), findsOneWidget);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Remove Phone')),
      matchesSemantics(
        isButton: true,
        hasEnabledState: true,
        isEnabled: false,
        hasTapAction: false,
        label: 'Remove Phone',
      ),
    );

    await tester.tap(find.text('Phone'));
    await tester.pumpAndSettle();
    expect(find.text('Product $_phoneProduct'), findsOneWidget);
  });

  testWidgets('the cart tab hides the badge at zero', (tester) async {
    stubLoad(const []);
    final bloc = buildBloc();
    await settleLoad(bloc);
    await pumpShell(tester, bloc);
    await tester.pumpAndSettle();

    expect(find.byType(Badge), findsNothing);
  });

  testWidgets('the cart tab badge is the sum of displayed quantities', (
    tester,
  ) async {
    stubLoad([
      _line(quantity: 2),
      _line(
        variantId: _tabletVariant,
        productId: _tabletProduct,
        name: 'Tablet',
        quantity: 1,
      ),
    ]);
    final bloc = buildBloc();
    await settleLoad(bloc);
    await pumpShell(tester, bloc);
    await tester.pumpAndSettle();

    expect(find.text('3'), findsOneWidget);
    expect(find.bySemanticsLabel('3 items in cart'), findsOneWidget);
  });

  testWidgets('a guest cart shows hydrated lines and the badge total', (
    tester,
  ) async {
    seedGuest([_guestLine(quantity: 2)]);
    final bloc = buildBloc();
    await settleGuest(bloc);
    await pumpCart(tester, bloc);
    await tester.pumpAndSettle();

    expect(find.text('Phone'), findsOneWidget);
    expect(find.text('2 items'), findsOneWidget);

    await pumpShell(tester, bloc);
    await tester.pumpAndSettle();
    expect(find.text('2'), findsOneWidget);
  });

  testWidgets('an empty guest cart offers continue shopping', (tester) async {
    final bloc = buildBloc();
    await settleGuest(bloc);
    await pumpCart(tester, bloc);
    await tester.pumpAndSettle();

    expect(find.text('Your cart is empty'), findsOneWidget);
    expect(find.text('Proceed to checkout'), findsNothing);
  });

  testWidgets('a guest cart load shows the skeleton', (tester) async {
    final gate = Completer<Result<List<GuestCartItem>>>();
    when(repository.readGuestCart).thenAnswer((_) => gate.future);
    final bloc = buildBloc();

    await pumpCart(tester, bloc);
    bloc.add(const CartAuthChanged(isAuthenticated: false));
    await tester.pump();
    expect(bloc.state, isA<CartLoading>());
    expect(skeleton, findsOneWidget);
    expect(find.text('Your cart is empty'), findsNothing);

    gate.complete(const Ok(<GuestCartItem>[]));
    await tester.pumpAndSettle();
    expect(find.text('Your cart is empty'), findsOneWidget);
  });

  testWidgets('a guest load failure can be retried', (tester) async {
    var reads = 0;
    when(repository.readGuestCart).thenAnswer((_) async {
      reads += 1;
      if (reads == 1) {
        return const Err(NetworkFailure());
      }
      return Ok(List<GuestCartItem>.of(guestItems));
    });
    seedGuest([_guestLine()]);
    final bloc = buildBloc();
    await settleGuest(bloc);
    await pumpCart(tester, bloc);
    await tester.pumpAndSettle();

    expect(find.text('Could not load your cart'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Phone'), findsOneWidget);
  });

  testWidgets('guest persist failure keeps controls enabled and retries', (
    tester,
  ) async {
    seedGuest([_guestLine()]);
    writeResult = const Err(UnexpectedFailure());
    final bloc = buildBloc();
    await settleGuest(bloc);
    await pumpCart(tester, bloc);
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Increase quantity'));
    await tester.pumpAndSettle();

    expect(find.text("Couldn't save your cart."), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(iconButton(tester, 'Increase quantity').onPressed, isNotNull);

    writeResult = const Ok<void>(null);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text("Couldn't save your cart."), findsNothing);
    expect(guestItems.single.qty, 2);
  });

  testWidgets('syncing disables cart controls and checkout', (tester) async {
    seedGuest([_guestLine()]);
    mergeGate = Completer<Result<GuestCartMergeResult>>();
    final bloc = buildBloc();
    await settleGuest(bloc);
    bloc.add(const CartAuthChanged(isAuthenticated: true));
    await pumpCart(tester, bloc);
    await tester.pump();
    await tester.pump();

    expect(find.text('Syncing your cart…'), findsOneWidget);
    expect(iconButton(tester, 'Increase quantity').onPressed, isNull);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Proceed to checkout'),
          )
          .onPressed,
      isNull,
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
    await tester.pumpAndSettle();
  });

  testWidgets('merge failure keeps guest lines and retries', (tester) async {
    seedGuest([_guestLine()]);
    mergeResult = const Err(NetworkFailure());
    final bloc = buildBloc();
    await settleGuest(bloc);
    await pumpCart(tester, bloc);
    bloc.add(const CartAuthChanged(isAuthenticated: true));
    await tester.pumpAndSettle();

    expect(find.text("Couldn't sync your cart"), findsOneWidget);
    expect(
      find.text('Your guest cart items are safely preserved.'),
      findsOneWidget,
    );
    expect(find.text('Phone'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Proceed to checkout'),
          )
          .onPressed,
      isNull,
    );
  });

  testWidgets('an adjusted merge shows the adjustment banner', (tester) async {
    seedGuest([_guestLine(quantity: 4)]);
    mergeResult = Ok(
      GuestCartMergeResult(
        cart: [_line(quantity: 2)],
        adjusted: const [
          GuestCartMergeAdjustment(
            variantId: _phoneVariant,
            requested: 4,
            applied: 2,
          ),
        ],
        removed: const [],
      ),
    );
    final bloc = buildBloc();
    await settleGuest(bloc);
    await pumpCart(tester, bloc);
    bloc.add(const CartAuthChanged(isAuthenticated: true));
    await tester.pumpAndSettle();

    expect(find.text('Some items were adjusted'), findsOneWidget);
    expect(find.text('Phone'), findsOneWidget);
  });

  testWidgets('a 51st guest line shows the cap and keeps existing lines', (
    tester,
  ) async {
    final lines = [
      for (var i = 0; i < 50; i++)
        _guestLine(
          variantId: 'a3000000-0000-4000-8000-${i.toString().padLeft(12, '0')}',
          name: 'Item $i',
        ),
    ];
    seedGuest(lines);
    final bloc = buildBloc();
    await settleGuest(bloc);
    bloc.add(
      CartAddRequested(
        variantId: 'a3000000-0000-4000-8000-000000000099',
        quantity: 1,
        seed: CartLineSeed(
          productId: _phoneProduct,
          unitPricePiasters: 10000,
          name: 'Extra',
          color: 'Titanium Gray',
          storageOrSize: '256 GB',
          thumbnailPath: null,
          stock: 8,
        ),
      ),
    );
    await pumpCart(tester, bloc);
    await tester.pumpAndSettle();

    expect(find.text('Your cart already has 50 items.'), findsOneWidget);
    expect(find.text("Couldn't save your cart."), findsNothing);
    expect(find.text('Retry'), findsNothing);
    expect(find.text('Item 0'), findsOneWidget);
    expect((bloc.state as CartReady).displayed, hasLength(50));
    expect((bloc.state as CartReady).persistFailed, isFalse);
  });

  testWidgets('leftover-clear freeze disables edits and hides persist copy', (
    tester,
  ) async {
    seedGuest([_guestLine()]);
    mergeResult = Ok(
      GuestCartMergeResult(
        cart: [_line()],
        adjusted: const [],
        removed: const [],
      ),
    );
    clearResult = const Err(UnexpectedFailure());
    final bloc = buildBloc();
    await settleGuest(bloc);
    bloc.add(const CartAuthChanged(isAuthenticated: true));
    await bloc.stream.firstWhere(
      (state) => state is CartReady && state.localClearFailed,
    );
    bloc.add(const CartResetRequested());
    await bloc.stream.firstWhere(
      (state) => state is CartReady && state.needsLocalClear,
    );
    await pumpCart(tester, bloc);
    await tester.pumpAndSettle();

    expect(find.text("Couldn't clear the previous cart."), findsOneWidget);
    expect(find.text("Couldn't save your cart."), findsNothing);
    expect(find.text('Phone'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(iconButton(tester, 'Increase quantity').onPressed, isNull);
    expect(iconButton(tester, 'Remove Phone').onPressed, isNull);
    expect(find.bySemanticsLabel('Remove Phone'), findsOneWidget);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Remove Phone')),
      matchesSemantics(
        isButton: true,
        hasEnabledState: true,
        isEnabled: false,
        hasTapAction: false,
        label: 'Remove Phone',
      ),
    );
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Proceed to checkout'),
          )
          .onPressed,
      isNull,
    );

    await tester.tap(find.byTooltip('Increase quantity'));
    await tester.pump();
    expect((bloc.state as CartReady).displayed.single.quantity, 1);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text("Couldn't clear the previous cart."), findsOneWidget);
    expect((bloc.state as CartReady).needsLocalClear, isTrue);

    clearResult = const Ok<void>(null);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Your cart is empty'), findsOneWidget);
    expect((bloc.state as CartReady).needsLocalClear, isFalse);
  });
}

CartLine _guestLine({
  String variantId = _phoneVariant,
  String productId = _phoneProduct,
  String name = 'Phone',
  int quantity = 1,
  int unitPricePiasters = 10000,
  String? color = 'Titanium Gray',
  String? storageOrSize = '256 GB',
  int stock = 8,
}) {
  return _line(
    variantId: variantId,
    productId: productId,
    name: name,
    quantity: quantity,
    unitPricePiasters: unitPricePiasters,
    color: color,
    storageOrSize: storageOrSize,
    stock: stock,
  );
}

CartLine _line({
  String variantId = _phoneVariant,
  String productId = _phoneProduct,
  String name = 'Phone',
  int quantity = 1,
  int unitPricePiasters = 10000,
  String? color = 'Titanium Gray',
  String? storageOrSize = '256 GB',
  int stock = 8,
  bool isAvailable = true,
}) {
  return CartLine(
    id: 'line-$variantId',
    createdAt: DateTime.utc(2026),
    variantId: variantId,
    productId: productId,
    quantity: quantity,
    unitPricePiasters: unitPricePiasters,
    name: name,
    color: color,
    storageOrSize: storageOrSize,
    thumbnailPath: null,
    stock: stock,
    isAvailable: isAvailable,
    isShort: stock < quantity,
  );
}
