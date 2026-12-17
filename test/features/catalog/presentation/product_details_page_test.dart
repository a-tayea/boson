import 'package:boson/core/error/result.dart';
import 'package:boson/core/theme/boson_theme.dart';
import 'package:boson/features/catalog/domain/entities/product.dart';
import 'package:boson/features/catalog/domain/entities/product_rating.dart';
import 'package:boson/features/catalog/domain/entities/product_variant.dart';
import 'package:boson/features/catalog/domain/repositories/catalog_repository.dart';
import 'package:boson/features/catalog/domain/use_cases/catalog_use_cases.dart';
import 'package:boson/features/catalog/presentation/catalog_image_urls.dart';
import 'package:boson/features/catalog/presentation/pages/product_details_page.dart';
import 'package:boson/features/catalog/presentation/product_details_cubit.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockCatalogRepository extends Mock implements CatalogRepository {}

const _categoryId = 'a1000000-0000-4000-8000-000000000001';
const _productId = 'a2000000-0000-4000-8000-000000000001';

void main() {
  final cubits = <ProductDetailsCubit>[];

  tearDown(() async {
    for (final cubit in cubits) {
      if (!cubit.isClosed) {
        await cubit.close();
      }
    }
    cubits.clear();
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
    );
    await tester.pumpAndSettle();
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
}) {
  return ProductVariant(
    id: id,
    productId: _productId,
    color: color,
    storageOrSize: storageOrSize,
    pricePiasters: pricePiasters,
    stock: stock,
    thumbnailPath: null,
    imagePaths: const [],
  );
}
