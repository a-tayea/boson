import 'package:boson/core/error/result.dart';
import 'package:boson/core/theme/boson_theme.dart';
import 'package:boson/features/catalog/domain/catalog_filters.dart';
import 'package:boson/features/catalog/domain/entities/category.dart';
import 'package:boson/features/catalog/domain/entities/product_listing.dart';
import 'package:boson/features/catalog/domain/entities/product_rating.dart';
import 'package:boson/features/catalog/domain/product_list_query.dart';
import 'package:boson/features/catalog/domain/repositories/catalog_repository.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_filter_sheet.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockCatalogRepository extends Mock implements CatalogRepository {}

const _phonesId = 'a1000000-0000-4000-8000-000000000001';

void main() {
  late _MockCatalogRepository repository;

  setUpAll(() {
    registerFallbackValue(ProductListQuery());
  });

  setUp(() {
    repository = _MockCatalogRepository();
    when(() => repository.getProducts(any())).thenAnswer(
      (_) async =>
          Ok([_listing(price: 10000), _listing(index: 2, price: 20000)]),
    );
  });

  Future<void> pumpHost(
    WidgetTester tester, {
    required CatalogFilters applied,
    required bool includeCategory,
    required ValueChanged<CatalogFilters> onApply,
    required VoidCallback onClear,
  }) async {
    tester.view.physicalSize = const Size(400, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      RepositoryProvider<CatalogRepository>.value(
        value: repository,
        child: MaterialApp(
          theme: bosonTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              return Scaffold(
                body: TextButton(
                  onPressed: () {
                    showCatalogFilterSheet(
                      context: context,
                      applied: applied,
                      categories: [_phones()],
                      includeCategory: includeCategory,
                      searchText: '',
                      lockedCategoryId: includeCategory ? null : _phonesId,
                      onApply: onApply,
                      onClear: onClear,
                    );
                  },
                  child: const Text('Open'),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> openSheet(WidgetTester tester) async {
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  testWidgets('apply writes the 4+ draft', (tester) async {
    CatalogFilters? applied;
    await pumpHost(
      tester,
      applied: CatalogFilters.empty,
      includeCategory: true,
      onApply: (filters) => applied = filters,
      onClear: () {},
    );
    await openSheet(tester);

    expect(find.text('Minimum rating'), findsOneWidget);
    expect(find.text('3+'), findsOneWidget);
    expect(find.text('4+'), findsOneWidget);
    expect(find.text('Excludes unrated products'), findsOneWidget);

    await tester.tap(find.text('4+'));
    await tester.pump();
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    expect(applied, CatalogFilters(minRating: 4));
  });

  testWidgets('closing without apply discards the rating draft', (
    tester,
  ) async {
    var applyCount = 0;
    var clearCount = 0;
    await pumpHost(
      tester,
      applied: CatalogFilters.empty,
      includeCategory: true,
      onApply: (_) => applyCount++,
      onClear: () => clearCount++,
    );
    await openSheet(tester);
    await tester.tap(find.text('4+'));
    await tester.pump();
    await tester.tap(find.byTooltip('Close filters'));
    await tester.pumpAndSettle();

    expect(applyCount, 0);
    expect(clearCount, 0);
    expect(find.text('Minimum rating'), findsNothing);
  });

  testWidgets('tapping the selected rating pill clears that draft', (
    tester,
  ) async {
    CatalogFilters? applied;
    await pumpHost(
      tester,
      applied: CatalogFilters(minRating: 4),
      includeCategory: true,
      onApply: (filters) => applied = filters,
      onClear: () {},
    );
    await openSheet(tester);
    await tester.tap(find.text('4+'));
    await tester.pump();
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    expect(applied, CatalogFilters.empty);
  });

  testWidgets('category mode hides the category picker and keeps rating', (
    tester,
  ) async {
    await pumpHost(
      tester,
      applied: CatalogFilters.empty,
      includeCategory: false,
      onApply: (_) {},
      onClear: () {},
    );
    await openSheet(tester);

    expect(find.text('Category'), findsNothing);
    expect(find.text('Phones'), findsNothing);
    expect(find.text('Minimum rating'), findsOneWidget);
    expect(find.text('3+'), findsOneWidget);
    expect(find.text('4+'), findsOneWidget);
  });

  testWidgets('the price span read does not send a rating predicate', (
    tester,
  ) async {
    await pumpHost(
      tester,
      applied: CatalogFilters(minRating: 4),
      includeCategory: true,
      onApply: (_) {},
      onClear: () {},
    );
    await openSheet(tester);

    final queries = verify(() => repository.getProducts(captureAny())).captured
        .cast<ProductListQuery>();
    expect(queries, isNotEmpty);
    for (final query in queries) {
      expect(query.filters.minRating, isNull);
      expect(query.filters.inStockOnly, isFalse);
    }
  });
}

Category _phones() {
  return Category(
    id: _phonesId,
    name: 'Phones',
    slug: 'phones',
    createdAt: DateTime.utc(2026, 1, 1),
  );
}

ProductListing _listing({int index = 1, required int price}) {
  final suffix = index.toRadixString(16).padLeft(12, '0');
  return ProductListing(
    id: 'a2000000-0000-4000-8000-$suffix',
    categoryId: _phonesId,
    name: 'Product $index',
    description: 'Listing.',
    createdAt: DateTime.utc(2026, 6, 17, 17),
    rating: const ProductRating(average: 4.8, count: 12),
    minPricePiasters: price,
    inStock: true,
    thumbnailPath: null,
  );
}
