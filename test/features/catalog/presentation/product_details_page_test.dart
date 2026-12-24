import 'dart:async';

import 'package:boson/core/error/result.dart';
import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_theme.dart';
import 'package:boson/features/auth/domain/entities/auth_change.dart';
import 'package:boson/features/auth/domain/repositories/auth_repository.dart';
import 'package:boson/features/auth/domain/use_cases/auth_use_cases.dart';
import 'package:boson/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:boson/features/catalog/domain/entities/product.dart';
import 'package:boson/features/catalog/domain/entities/product_listing.dart';
import 'package:boson/features/catalog/domain/entities/product_rating.dart';
import 'package:boson/features/catalog/domain/entities/product_variant.dart';
import 'package:boson/features/catalog/domain/repositories/catalog_repository.dart';
import 'package:boson/features/catalog/domain/use_cases/catalog_use_cases.dart';
import 'package:boson/features/catalog/presentation/catalog_image_urls.dart';
import 'package:boson/features/catalog/presentation/pages/product_details_page.dart';
import 'package:boson/features/catalog/presentation/product_details_cubit.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_image.dart';
import 'package:boson/features/catalog/presentation/widgets/product_image_carousel.dart';
import 'package:boson/features/wishlist/domain/repositories/wishlist_repository.dart';
import 'package:boson/features/wishlist/domain/use_cases/wishlist_use_cases.dart';
import 'package:boson/features/wishlist/presentation/bloc/wishlist_bloc.dart';
import 'package:boson/features/wishlist/presentation/widgets/wishlist_button.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockCatalogRepository extends Mock implements CatalogRepository {}

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockWishlistRepository extends Mock implements WishlistRepository {}

const _categoryId = 'a1000000-0000-4000-8000-000000000001';
const _productId = 'a2000000-0000-4000-8000-000000000001';

void main() {
  final cubits = <ProductDetailsCubit>[];

  setUpAll(() {
    registerFallbackValue(<String>[]);
  });
  late _MockAuthRepository authRepository;
  late _MockWishlistRepository wishlistRepository;
  late _MockCatalogRepository wishlistCatalogRepository;
  late StreamController<AuthChange> authChanges;
  late AuthBloc authBloc;
  late WishlistBloc wishlistBloc;

  setUp(() {
    authRepository = _MockAuthRepository();
    wishlistRepository = _MockWishlistRepository();
    wishlistCatalogRepository = _MockCatalogRepository();
    authChanges = StreamController<AuthChange>.broadcast();
    when(authRepository.watchAuthChanges).thenAnswer((_) => authChanges.stream);
    when(authRepository.getCurrentUser).thenAnswer((_) => const Ok(null));
    when(authRepository.signOut).thenAnswer((_) async => const Ok<void>(null));
    when(authRepository.captureSignOutFence).thenReturn(0);
    when(() => authRepository.discardRecoveryAttempt(any())).thenReturn(null);
    when(() => authRepository.signOutRecoveryIfCurrent(any()))
        .thenAnswer((_) async => const Ok(false));
    when(wishlistRepository.getProductIds)
        .thenAnswer((_) async => const Ok(<String>[]));
    when(() => wishlistCatalogRepository.getListingsByIds(any()))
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
    wishlistBloc = WishlistBloc(
      getWishlistProductIds: GetWishlistProductIds(wishlistRepository),
      setWishlistItem: SetWishlistItem(wishlistRepository),
      getListingsByIds: GetListingsByIds(wishlistCatalogRepository),
    );
  });

  tearDown(() async {
    for (final cubit in cubits) {
      if (!cubit.isClosed) {
        await cubit.close();
      }
    }
    cubits.clear();
    await wishlistBloc.close();
    await authBloc.close();
    await authChanges.close();
  });

  Future<List<(String, int)>> pumpDetails(
    WidgetTester tester,
    Product product,
  ) async {
    final repository = _MockCatalogRepository();
    when(() => repository.getProductDetails(_productId))
        .thenAnswer((_) async => Ok(product));
    final cubit = ProductDetailsCubit(
      GetProductDetails(repository),
      productId: _productId,
    );
    cubits.add(cubit);
    final calls = <(String, int)>[];
    tester.view.physicalSize = const Size(400, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      RepositoryProvider<CatalogImageUrls>.value(
        value: const CatalogImageUrls('https://example.test'),
        child: BlocProvider<AuthBloc>.value(
          value: authBloc,
          child: BlocProvider<WishlistBloc>.value(
            value: wishlistBloc,
            child: BlocProvider.value(
              value: cubit,
              child: MaterialApp(
                theme: bosonTheme,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: ProductDetailsPage(
                  onAddToCart: (id, quantity) => calls.add((id, quantity)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(WishlistButton), findsOneWidget);
    return calls;
  }

  IconButton stepperButton(WidgetTester tester, String tooltip) {
    return tester.widget<IconButton>(
      find.ancestor(
        of: find.byTooltip(tooltip),
        matching: find.byType(IconButton),
      ),
    );
  }

  testWidgets('the default pair can be added at quantity 1', (tester) async {
    final calls = await pumpDetails(
      tester,
      _product(
        variants: [
          _variant(
            id: 'a',
            color: 'White',
            storageOrSize: '8 kg',
            pricePiasters: 10000,
            stock: 6,
          ),
          _variant(
            id: 'b',
            color: 'Silver',
            storageOrSize: '7 kg',
            pricePiasters: 20000,
            stock: 8,
          ),
        ],
      ),
    );

    expect(find.text('Color'), findsOneWidget);
    expect(find.text('Storage'), findsOneWidget);
    expect(find.text('White'), findsNWidgets(2));
    expect(find.text('8 kg'), findsNWidgets(2));
    expect(find.text('Silver'), findsOneWidget);
    expect(find.text('7 kg'), findsOneWidget);
    expect(find.text('100.00 EGP'), findsOneWidget);
    expect(find.text('In stock'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(stepperButton(tester, 'Decrease quantity').onPressed, isNull);
    expect(stepperButton(tester, 'Increase quantity').onPressed, isNotNull);

    await tester.tap(find.widgetWithText(FilledButton, 'Add to cart'));
    await tester.pump();
    expect(calls, [('a', 1)]);

    for (var step = 0; step < 5; step++) {
      await tester.tap(find.byTooltip('Increase quantity'));
      await tester.pump();
    }
    expect(find.text('6'), findsOneWidget);
    expect(stepperButton(tester, 'Increase quantity').onPressed, isNull);

    await tester.tap(find.byTooltip('Decrease quantity'));
    await tester.pump();
    expect(find.text('5'), findsOneWidget);
    expect(stepperButton(tester, 'Increase quantity').onPressed, isNotNull);
    expect(stepperButton(tester, 'Decrease quantity').onPressed, isNotNull);
  });

  testWidgets('the details stepper announces quantity for the product', (
    tester,
  ) async {
    await pumpDetails(
      tester,
      _product(variants: [_variant(id: 'a', pricePiasters: 20000, stock: 6)]),
    );

    expect(
      find.bySemanticsLabel(RegExp('Quantity for Tornado washer')),
      findsOneWidget,
    );
    expect(find.byTooltip('Decrease quantity'), findsOneWidget);
    expect(find.byTooltip('Increase quantity'), findsOneWidget);
  });

  testWidgets('a variant chip keeps a 48 dp interactive target', (
    tester,
  ) async {
    await pumpDetails(
      tester,
      _product(
        variants: [
          _variant(
            id: 'a',
            color: 'White',
            storageOrSize: '8 kg',
            pricePiasters: 10000,
            stock: 6,
          ),
          _variant(
            id: 'b',
            color: 'Silver',
            storageOrSize: '7 kg',
            pricePiasters: 20000,
            stock: 8,
          ),
        ],
      ),
    );

    final chip = find.widgetWithText(ChoiceChip, 'Silver');
    expect(chip, findsOneWidget);
    final chipRect = tester.getRect(chip);
    final visualRect = tester.getRect(
      find.descendant(of: chip, matching: find.byType(Material)).first,
    );
    const target = BosonSpacing.touchTarget;
    final center = chipRect.center;
    final probes = <Offset>[
      Offset(center.dx - target / 2 + 1, center.dy),
      Offset(center.dx + target / 2 - 1, center.dy),
      Offset(center.dx, center.dy - target / 2 + 1),
      Offset(center.dx, center.dy + target / 2 - 1),
    ];
    for (final point in probes) {
      expect(
        _hitsFinder(tester, chip, point),
        isTrue,
        reason: 'chip should receive a hit at $point inside a 48 dp target',
      );
    }

    final paddedTap = Offset(center.dx, chipRect.top + 1);
    expect(visualRect.contains(paddedTap), isFalse);
    await tester.tapAt(paddedTap);
    await tester.pumpAndSettle();
    expect(find.text('Silver'), findsNWidgets(2));
    expect(find.text('200.00 EGP'), findsOneWidget);
  });

  testWidgets('the other color snaps size, price, stock, and quantity', (
    tester,
  ) async {
    await pumpDetails(
      tester,
      _product(
        variants: [
          _variant(
            id: 'a',
            color: 'White',
            storageOrSize: '8 kg',
            pricePiasters: 10000,
            stock: 8,
          ),
          _variant(
            id: 'c',
            color: 'Silver',
            storageOrSize: '7 kg',
            pricePiasters: 15000,
            stock: 3,
          ),
        ],
      ),
    );

    await tester.tap(find.byTooltip('Increase quantity'));
    await tester.pump();
    expect(find.text('2'), findsOneWidget);

    await tester.tap(find.text('Silver'));
    await tester.pumpAndSettle();

    expect(find.text('7 kg'), findsNWidgets(2));
    expect(find.text('8 kg'), findsOneWidget);
    expect(find.text('150.00 EGP'), findsOneWidget);
    expect(find.text('Only 3 left'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('2'), findsNothing);
  });

  testWidgets('a disabled chip does not change the selection or add', (
    tester,
  ) async {
    final calls = await pumpDetails(
      tester,
      _product(
        variants: [
          _variant(
            id: 'a',
            color: 'Midnight',
            storageOrSize: '8 kg',
            pricePiasters: 5000,
            stock: 0,
          ),
          _variant(
            id: 'b',
            color: 'White',
            storageOrSize: '8 kg',
            pricePiasters: 10000,
            stock: 8,
          ),
        ],
      ),
    );

    await tester.tap(find.text('Midnight'));
    await tester.pump();

    expect(find.text('White'), findsNWidgets(2));
    expect(find.text('100.00 EGP'), findsOneWidget);
    expect(calls, isEmpty);
  });

  testWidgets('no-option hides chips and an empty stock cannot be added', (
    tester,
  ) async {
    await pumpDetails(
      tester,
      _product(
        name: 'LG Dual Inverter',
        variants: [_variant(id: 'a', pricePiasters: 20000, stock: 6)],
      ),
    );

    expect(find.text('Color'), findsNothing);
    expect(find.text('Storage'), findsNothing);
    expect(find.text('Add to cart'), findsOneWidget);

    final calls = await pumpDetails(
      tester,
      _product(
        variants: [
          _variant(
            id: 'steel',
            color: 'Brushed Steel',
            pricePiasters: 10000,
            stock: 0,
          ),
          _variant(
            id: 'black',
            color: 'Matte Black',
            pricePiasters: 20000,
            stock: 0,
          ),
        ],
      ),
    );

    expect(find.widgetWithText(FilledButton, 'Out of stock'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
    expect(stepperButton(tester, 'Decrease quantity').onPressed, isNull);
    expect(stepperButton(tester, 'Increase quantity').onPressed, isNull);

    await tester.tap(find.widgetWithText(FilledButton, 'Out of stock'));
    await tester.pump();
    expect(calls, isEmpty);
  });

  testWidgets('empty paths and a null thumbnail keep one empty well', (
    tester,
  ) async {
    await pumpDetails(
      tester,
      _product(variants: [_variant(id: 'a', pricePiasters: 20000, stock: 6)]),
    );

    expect(
      find.bySemanticsLabel('Tornado washer. Image 1 of 1'),
      findsOneWidget,
    );
    expect(find.byKey(ProductImageCarousel.dotsKey), findsNothing);
    expect(tester.widget<CatalogImage>(find.byType(CatalogImage)).url, isNull);
  });

  testWidgets('empty paths fall back to the thumbnail as one page', (
    tester,
  ) async {
    await pumpDetails(
      tester,
      _product(
        variants: [
          _variant(
            id: 'a',
            pricePiasters: 20000,
            stock: 6,
            thumbnailPath: 'thumb.png',
          ),
        ],
      ),
    );

    expect(
      find.bySemanticsLabel('Tornado washer. Image 1 of 1'),
      findsOneWidget,
    );
    expect(find.byKey(ProductImageCarousel.dotsKey), findsNothing);
    expect(
      tester.widget<CatalogImage>(find.byType(CatalogImage)).url,
      'https://example.test/storage/v1/object/public/product-images/thumb.png',
    );
  });

  testWidgets('a color change returns the carousel to the first image', (
    tester,
  ) async {
    await pumpDetails(
      tester,
      _product(
        variants: [
          _variant(
            id: 'a',
            color: 'White',
            storageOrSize: '8 kg',
            pricePiasters: 10000,
            stock: 8,
            imagePaths: const ['white-1.png', 'white-2.png'],
          ),
          _variant(
            id: 'c',
            color: 'Silver',
            storageOrSize: '7 kg',
            pricePiasters: 15000,
            stock: 3,
            imagePaths: const ['silver-1.png', 'silver-2.png'],
          ),
        ],
      ),
    );

    expect(
      find.bySemanticsLabel('Tornado washer. Image 1 of 2'),
      findsOneWidget,
    );
    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsLabel('Tornado washer. Image 2 of 2'),
      findsOneWidget,
    );

    await tester.tap(find.text('Silver'));
    await tester.pumpAndSettle();

    expect(
      find.bySemanticsLabel('Tornado washer. Image 1 of 2'),
      findsOneWidget,
    );
  });

  testWidgets('a size change resets even when the color repeats the paths', (
    tester,
  ) async {
    await pumpDetails(
      tester,
      _product(
        variants: [
          _variant(
            id: 'a',
            color: 'White',
            storageOrSize: '8 kg',
            pricePiasters: 10000,
            stock: 8,
            imagePaths: const ['white-1.png', 'white-2.png'],
          ),
          _variant(
            id: 'b',
            color: 'White',
            storageOrSize: '7 kg',
            pricePiasters: 12000,
            stock: 8,
            imagePaths: const ['white-1.png', 'white-2.png'],
          ),
        ],
      ),
    );

    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsLabel('Tornado washer. Image 2 of 2'),
      findsOneWidget,
    );

    await tester.tap(find.text('7 kg'));
    await tester.pumpAndSettle();

    expect(
      find.bySemanticsLabel('Tornado washer. Image 1 of 2'),
      findsOneWidget,
    );
  });
}

bool _hitsFinder(WidgetTester tester, Finder finder, Offset globalPosition) {
  final targets = <RenderObject>{};
  for (final element in finder.evaluate()) {
    void collect(Element current) {
      final renderObject = current.renderObject;
      if (renderObject != null) {
        targets.add(renderObject);
      }
      current.visitChildren(collect);
    }

    collect(element);
  }
  return tester
      .hitTestOnBinding(globalPosition)
      .path
      .any((entry) => targets.contains(entry.target));
}

Product _product({
  String name = 'Tornado washer',
  List<ProductVariant> variants = const [],
}) {
  return Product(
    id: _productId,
    categoryId: _categoryId,
    name: name,
    description: 'Quiet wash.',
    specs: null,
    rating: const ProductRating(average: null, count: 0),
    createdAt: DateTime.utc(2026, 6, 17, 17),
    variants: variants,
  );
}

ProductVariant _variant({
  required String id,
  required int pricePiasters,
  required int stock,
  String? color,
  String? storageOrSize,
  String? thumbnailPath,
  List<String> imagePaths = const [],
}) {
  return ProductVariant(
    id: id,
    productId: _productId,
    color: color,
    storageOrSize: storageOrSize,
    pricePiasters: pricePiasters,
    stock: stock,
    thumbnailPath: thumbnailPath,
    imagePaths: imagePaths,
  );
}
