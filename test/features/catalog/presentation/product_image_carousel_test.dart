import 'package:boson/core/theme/boson_theme.dart';
import 'package:boson/features/catalog/presentation/catalog_image_urls.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_image.dart';
import 'package:boson/features/catalog/presentation/widgets/product_image_carousel.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpCarousel(
    WidgetTester tester, {
    required List<String> paths,
    String productName = 'LG Dual Inverter',
  }) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      RepositoryProvider<CatalogImageUrls>.value(
        value: const CatalogImageUrls('https://example.test'),
        child: MaterialApp(
          theme: bosonTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ProductImageCarousel(paths: paths, productName: productName),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> swipeToNext(WidgetTester tester) async {
    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await tester.pumpAndSettle();
  }

  testWidgets('swipe moves to the next image and updates the dots', (
    tester,
  ) async {
    await pumpCarousel(
      tester,
      paths: const ['one.png', 'two.png', 'three.png'],
    );

    expect(
      find.bySemanticsLabel('LG Dual Inverter. Image 1 of 3'),
      findsOneWidget,
    );
    expect(find.byKey(ProductImageCarousel.dotsKey), findsOneWidget);

    await swipeToNext(tester);

    expect(
      find.bySemanticsLabel('LG Dual Inverter. Image 2 of 3'),
      findsOneWidget,
    );
    expect(find.byKey(ProductImageCarousel.dotsKey), findsOneWidget);
  });

  testWidgets('a single image hides the page dots', (tester) async {
    await pumpCarousel(tester, paths: const ['one.png']);

    expect(
      find.bySemanticsLabel('LG Dual Inverter. Image 1 of 1'),
      findsOneWidget,
    );
    expect(find.byKey(ProductImageCarousel.dotsKey), findsNothing);
    expect(find.byType(PageView), findsOneWidget);
  });

  testWidgets('empty paths still show one empty well', (tester) async {
    await pumpCarousel(tester, paths: const []);

    expect(
      find.bySemanticsLabel('LG Dual Inverter. Image 1 of 1'),
      findsOneWidget,
    );
    expect(find.byKey(ProductImageCarousel.dotsKey), findsNothing);
    expect(find.byType(CatalogImage), findsOneWidget);
    expect(tester.widget<CatalogImage>(find.byType(CatalogImage)).url, isNull);
  });
}
