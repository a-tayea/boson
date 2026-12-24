import 'dart:async';

import 'package:boson/core/error/result.dart';
import 'package:boson/features/catalog/domain/entities/category.dart';
import 'package:boson/features/catalog/domain/entities/product_listing.dart';
import 'package:boson/features/catalog/domain/entities/product_rating.dart';
import 'package:boson/features/catalog/domain/product_list_query.dart';
import 'package:boson/features/catalog/domain/repositories/catalog_repository.dart';
import 'package:boson/features/catalog/domain/use_cases/catalog_use_cases.dart';
import 'package:boson/features/catalog/presentation/bloc/product_list_bloc.dart';
import 'package:boson/features/catalog/presentation/bloc/product_list_event.dart';
import 'package:boson/features/catalog/presentation/bloc/product_list_state.dart';
import 'package:boson/features/catalog/presentation/catalog_refresh.dart';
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
    when(repository.getCategories).thenAnswer((_) async => Ok([_phones()]));
  });

  ProductListBloc buildBloc() {
    return ProductListBloc(
      getCategories: GetCategories(repository),
      getProducts: GetProducts(repository),
    );
  }

  Future<ProductListBloc> loadedWithMore() async {
    when(() => repository.getProducts(any())).thenAnswer((invocation) async {
      final query = invocation.positionalArguments.single as ProductListQuery;
      if (query.offset == 0) {
        return Ok(
          List.generate(catalogPageSize + 1, (index) {
            return _listing(index: index + 1);
          }),
        );
      }
      return Ok([_listing(index: catalogPageSize + 1)]);
    });
    final bloc = buildBloc();
    bloc.add(const ProductListRequested());
    await _flush();
    return bloc;
  }

  test(
    'refreshCatalogList waits for refresh when load more finishes first',
    () async {
      final bloc = await loadedWithMore();
      addTearDown(bloc.close);

      final loadMore = Completer<Result<List<ProductListing>>>();
      final refreshPage = Completer<Result<List<ProductListing>>>();
      when(() => repository.getProducts(any())).thenAnswer((invocation) {
        final query = invocation.positionalArguments.single as ProductListQuery;
        if (query.offset > 0) {
          return loadMore.future;
        }
        return refreshPage.future;
      });

      bloc.add(const ProductListLoadMore());
      await _flush();
      expect(bloc.state, isA<ProductListLoadingMore>());

      loadMore.complete(Ok([_listing(index: catalogPageSize + 1)]));
      var refreshReturned = false;
      final refreshFuture = refreshCatalogList(bloc).then((_) {
        refreshReturned = true;
      });
      await _flush();

      expect(refreshReturned, isFalse);
      expect(bloc.state, isA<ProductListLoaded>());
      expect((bloc.state as ProductListLoaded).refreshing, isTrue);

      refreshPage.complete(Ok([_listing(index: 2)]));
      await refreshFuture.timeout(const Duration(seconds: 2));

      expect(refreshReturned, isTrue);
      final loaded = bloc.state as ProductListLoaded;
      expect(loaded.products, [_listing(index: 2)]);
      expect(loaded.refreshing, isFalse);
    },
  );

  test(
    'load more after refresh appends even if the stale page finishes later',
    () async {
      final bloc = await loadedWithMore();
      addTearDown(bloc.close);

      final staleLoadMore = Completer<Result<List<ProductListing>>>();
      final nextPage = Completer<Result<List<ProductListing>>>();
      var loadMoreCalls = 0;
      when(() => repository.getProducts(any())).thenAnswer((invocation) {
        final query = invocation.positionalArguments.single as ProductListQuery;
        if (query.offset > 0) {
          loadMoreCalls += 1;
          if (loadMoreCalls == 1) {
            return staleLoadMore.future;
          }
          return nextPage.future;
        }
        return Future.value(
          Ok(
            List.generate(catalogPageSize + 1, (index) {
              return _listing(index: index + 10);
            }),
          ),
        );
      });

      bloc.add(const ProductListLoadMore());
      await _flush();
      expect(bloc.state, isA<ProductListLoadingMore>());

      bloc.add(const ProductListRefreshRequested());
      await _flush();
      final refreshed = bloc.state as ProductListLoaded;
      expect(refreshed.products, hasLength(catalogPageSize));
      expect(refreshed.hasMore, isTrue);
      expect(refreshed.products.first, _listing(index: 10));

      bloc.add(const ProductListLoadMore());
      await _flush();
      expect(bloc.state, isA<ProductListLoadingMore>());
      expect(loadMoreCalls, 2);

      nextPage.complete(Ok([_listing(index: 99)]));
      await _flush();
      staleLoadMore.complete(Ok([_listing(index: catalogPageSize + 1)]));
      await _flush();

      final loaded = bloc.state as ProductListLoaded;
      expect(loaded.products, hasLength(catalogPageSize + 1));
      expect(loaded.products.last, _listing(index: 99));
      expect(loaded.products.first, _listing(index: 10));
    },
  );
}

Future<void> _flush() async {
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
}

Category _phones() {
  return Category(
    id: _phonesId,
    name: 'Phones',
    slug: 'phones',
    createdAt: DateTime.utc(2026, 1, 1),
  );
}

ProductListing _listing({int index = 1}) {
  final suffix = index.toRadixString(16).padLeft(12, '0');
  return ProductListing(
    id: 'a2000000-0000-4000-8000-$suffix',
    categoryId: _phonesId,
    name: index == 1 ? 'Galaxy S24 Ultra 5G' : 'Product $index',
    description: 'Titanium flagship.',
    createdAt: DateTime.utc(2026, 6, 17, 17),
    rating: const ProductRating(average: 4.8, count: 128),
    minPricePiasters: 4899000,
    inStock: true,
    thumbnailPath: 'phones/galaxy-s24-ultra-5g/titanium-gray/1.png',
  );
}
