import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/catalog/domain/catalog_filters.dart';
import 'package:boson/features/catalog/domain/entities/category.dart';
import 'package:boson/features/catalog/domain/entities/product_listing.dart';
import 'package:boson/features/catalog/domain/entities/product_rating.dart';
import 'package:boson/features/catalog/domain/product_list_query.dart';
import 'package:boson/features/catalog/domain/product_list_sort.dart';
import 'package:boson/features/catalog/domain/repositories/catalog_repository.dart';
import 'package:boson/features/catalog/domain/use_cases/catalog_use_cases.dart';
import 'package:boson/features/catalog/presentation/bloc/home_product_list_bloc.dart';
import 'package:boson/features/catalog/presentation/bloc/product_list_bloc.dart';
import 'package:boson/features/catalog/presentation/bloc/product_list_event.dart';
import 'package:boson/features/catalog/presentation/bloc/product_list_state.dart';
import 'package:fake_async/fake_async.dart';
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
  });

  ProductListBloc buildBloc() {
    return ProductListBloc(
      getCategories: GetCategories(repository),
      getProducts: GetProducts(repository),
    );
  }

  void stubCategories(List<Category> categories) {
    when(repository.getCategories).thenAnswer((_) async => Ok(categories));
  }

  void stubProducts(List<ProductListing> products) {
    when(() => repository.getProducts(any()))
        .thenAnswer((_) async => Ok(products));
  }

  blocTest<ProductListBloc, ProductListState>(
    'a home request loads the first page',
    build: buildBloc,
    setUp: () {
      stubCategories([_phones()]);
      stubProducts([_listing()]);
    },
    act: (bloc) => bloc.add(const ProductListRequested()),
    expect: () => [
      const ProductListLoading(generation: 1),
      ProductListLoaded(
        categories: [_phones()],
        products: [_listing()],
        categorySlug: null,
        generation: 1,
      ),
    ],
    verify: (_) {
      final query =
          verify(() => repository.getProducts(captureAny())).captured.single
              as ProductListQuery;
      expect(query, ProductListQuery(limit: catalogPageSize + 1));
      expect(query.categoryId, isNull);
      expect(query.offset, 0);
      expect(query.namePattern, isNull);
      expect(query.sort, ProductListSort.newest);
    },
  );

  blocTest<ProductListBloc, ProductListState>(
    'a known slug loads that category only',
    build: buildBloc,
    setUp: () {
      stubCategories([_phones()]);
      stubProducts([_listing()]);
    },
    act: (bloc) => bloc.add(const ProductListRequested(categorySlug: 'phones')),
    expect: () => [
      const ProductListLoading(generation: 1),
      ProductListLoaded(
        categories: [_phones()],
        products: [_listing()],
        categorySlug: 'phones',
        generation: 1,
      ),
    ],
    verify: (_) {
      final query =
          verify(() => repository.getProducts(captureAny())).captured.single
              as ProductListQuery;
      expect(
        query,
        ProductListQuery(categoryId: _phonesId, limit: catalogPageSize + 1),
      );
    },
  );

  blocTest<ProductListBloc, ProductListState>(
    'an empty product list keeps the categories and the slug',
    build: buildBloc,
    setUp: () {
      stubCategories([_phones()]);
      stubProducts(const []);
    },
    act: (bloc) => bloc.add(const ProductListRequested(categorySlug: 'phones')),
    expect: () => [
      const ProductListLoading(generation: 1),
      ProductListEmpty(
        categories: [_phones()],
        categorySlug: 'phones',
        generation: 1,
      ),
    ],
  );

  blocTest<ProductListBloc, ProductListState>(
    'a category failure does not query products',
    build: buildBloc,
    setUp: () {
      when(repository.getCategories)
          .thenAnswer((_) async => const Err(NetworkFailure()));
    },
    act: (bloc) => bloc.add(const ProductListRequested()),
    expect: () => [
      const ProductListLoading(generation: 1),
      const ProductListFailure(
        NetworkFailure(),
        categorySlug: null,
        generation: 1,
      ),
    ],
    verify: (_) {
      verifyNever(() => repository.getProducts(any()));
    },
  );

  blocTest<ProductListBloc, ProductListState>(
    'a product failure keeps the requested slug',
    build: buildBloc,
    setUp: () {
      stubCategories([_phones()]);
      when(() => repository.getProducts(any()))
          .thenAnswer((_) async => const Err(ServerFailure()));
    },
    act: (bloc) => bloc.add(const ProductListRequested(categorySlug: 'phones')),
    expect: () => [
      const ProductListLoading(generation: 1),
      const ProductListFailure(
        ServerFailure(),
        categorySlug: 'phones',
        generation: 1,
      ),
    ],
  );

  blocTest<ProductListBloc, ProductListState>(
    'an unknown slug is empty and does not query products',
    build: buildBloc,
    setUp: () {
      stubCategories([_phones()]);
    },
    act: (bloc) =>
        bloc.add(const ProductListRequested(categorySlug: 'missing')),
    expect: () => [
      const ProductListLoading(generation: 1),
      ProductListEmpty(
        categories: [_phones()],
        categorySlug: 'missing',
        generation: 1,
      ),
    ],
    verify: (_) {
      verifyNever(() => repository.getProducts(any()));
    },
  );

  blocTest<ProductListBloc, ProductListState>(
    'retry from a failure repeats that slug',
    build: buildBloc,
    seed: () => const ProductListFailure(
      NetworkFailure(),
      categorySlug: 'phones',
      generation: 1,
    ),
    setUp: () {
      stubCategories([_phones()]);
      stubProducts([_listing()]);
    },
    act: (bloc) => bloc.add(const ProductListRetried()),
    expect: () => [
      const ProductListLoading(generation: 1),
      ProductListLoaded(
        categories: [_phones()],
        products: [_listing()],
        categorySlug: 'phones',
        generation: 1,
      ),
    ],
    verify: (_) {
      final query =
          verify(() => repository.getProducts(captureAny())).captured.single
              as ProductListQuery;
      expect(query.categoryId, _phonesId);
    },
  );

  blocTest<ProductListBloc, ProductListState>(
    'retry from the idle state does nothing',
    build: buildBloc,
    act: (bloc) => bloc.add(const ProductListRetried()),
    expect: () => const <ProductListState>[],
    verify: (_) {
      verifyNever(repository.getCategories);
      verifyNever(() => repository.getProducts(any()));
    },
  );

  blocTest<ProductListBloc, ProductListState>(
    'retry from a loaded list does nothing',
    build: buildBloc,
    seed: () => ProductListLoaded(
      categories: [_phones()],
      products: [_listing()],
      categorySlug: null,
      generation: 1,
    ),
    act: (bloc) => bloc.add(const ProductListRetried()),
    expect: () => const <ProductListState>[],
    verify: (_) {
      verifyNever(repository.getCategories);
      verifyNever(() => repository.getProducts(any()));
    },
  );

  test('refresh from loaded keeps query, filters, sort, and slug', () {
    fakeAsync((async) {
      stubCategories([_phones()]);
      stubProducts([_listing()]);
      final bloc = buildBloc();
      bloc.add(const ProductListRequested(categorySlug: 'phones'));
      _settle(async);
      bloc.add(const ProductListSearchChanged('galaxy'));
      async.elapse(catalogSearchDebounce);
      _settle(async);
      bloc.add(ProductListFiltersChanged(CatalogFilters(inStockOnly: true)));
      _settle(async);
      bloc.add(const ProductListSortChanged(ProductListSort.priceAscending));
      _settle(async);
      expect(bloc.state, isA<ProductListLoaded>());

      stubProducts([_listing(index: 2)]);
      bloc.add(const ProductListRefreshRequested());
      _settle(async);

      final loaded = bloc.state as ProductListLoaded;
      expect(loaded.categorySlug, 'phones');
      expect(loaded.searchQuery, 'galaxy');
      expect(loaded.filters, CatalogFilters(inStockOnly: true));
      expect(loaded.sort, ProductListSort.priceAscending);
      expect(loaded.products, [_listing(index: 2)]);
      expect(loaded.refreshing, isFalse);
      final query =
          verify(() => repository.getProducts(captureAny())).captured.last
              as ProductListQuery;
      expect(query.categoryId, _phonesId);
      expect(query.searchText, 'galaxy');
      expect(query.filters, CatalogFilters(inStockOnly: true));
      expect(query.sort, ProductListSort.priceAscending);
      _finish(bloc, async);
    });
  });

  test('refresh from empty reloads the first page', () async {
    stubCategories([_phones()]);
    stubProducts(const []);
    final bloc = buildBloc();
    addTearDown(bloc.close);
    bloc.add(const ProductListRequested());
    await _flush();
    expect(bloc.state, isA<ProductListEmpty>());

    stubProducts([_listing()]);
    bloc.add(const ProductListRefreshRequested());
    await _flush();

    expect(
      bloc.state,
      ProductListLoaded(
        categories: [_phones()],
        products: [_listing()],
        categorySlug: null,
        generation: 2,
      ),
    );
  });

  test('refresh does not clear Home filters', () async {
    stubCategories([_phones()]);
    stubProducts([_listing()]);
    final bloc = buildBloc();
    addTearDown(bloc.close);
    bloc.add(const ProductListRequested());
    await _flush();
    bloc.add(ProductListFiltersChanged(CatalogFilters(inStockOnly: true)));
    await _flush();

    bloc.add(const ProductListRefreshRequested());
    await _flush();

    final loaded = bloc.state as ProductListLoaded;
    expect(loaded.categorySlug, isNull);
    expect(loaded.filters, CatalogFilters(inStockOnly: true));
    final query =
        verify(() => repository.getProducts(captureAny())).captured.last
            as ProductListQuery;
    expect(query.filters, CatalogFilters(inStockOnly: true));
    expect(query.categoryId, isNull);
  });

  test('refresh failure keeps the previous list', () async {
    stubCategories([_phones()]);
    stubProducts([_listing()]);
    final bloc = buildBloc();
    addTearDown(bloc.close);
    bloc.add(const ProductListRequested());
    await _flush();
    expect(bloc.state, isA<ProductListLoaded>());

    when(repository.getCategories)
        .thenAnswer((_) async => const Err(NetworkFailure()));
    bloc.add(const ProductListRefreshRequested());
    await _flush();

    expect(
      bloc.state,
      ProductListLoaded(
        categories: [_phones()],
        products: [_listing()],
        categorySlug: null,
        generation: 2,
        refreshFailure: const NetworkFailure(),
      ),
    );
  });

  test('refresh during load more reloads the first page', () async {
    stubCategories([_phones()]);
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
    addTearDown(bloc.close);
    bloc.add(const ProductListRequested());
    await _flush();
    expect((bloc.state as ProductListLoaded).hasMore, isTrue);

    final loadMore = Completer<Result<List<ProductListing>>>();
    when(() => repository.getProducts(any())).thenAnswer((invocation) {
      final query = invocation.positionalArguments.single as ProductListQuery;
      if (query.offset > 0) {
        return loadMore.future;
      }
      return Future.value(Ok([_listing(index: 2)]));
    });
    bloc.add(const ProductListLoadMore());
    await _flush();
    expect(bloc.state, isA<ProductListLoadingMore>());

    bloc.add(const ProductListRefreshRequested());
    await _flush();
    loadMore.complete(Ok([_listing(index: catalogPageSize + 1)]));
    await _flush();

    final loaded = bloc.state as ProductListLoaded;
    expect(loaded.products, [_listing(index: 2)]);
    expect(loaded.refreshing, isFalse);
    expect(loaded.hasMore, isFalse);
  });

  blocTest<ProductListBloc, ProductListState>(
    'refresh from loading does nothing',
    build: buildBloc,
    seed: () => const ProductListLoading(generation: 1),
    act: (bloc) => bloc.add(const ProductListRefreshRequested()),
    expect: () => const <ProductListState>[],
    verify: (_) {
      verifyNever(repository.getCategories);
      verifyNever(() => repository.getProducts(any()));
    },
  );

  test('a slower home response does not replace a newer category', () async {
    final gates = _Gates();
    gates.stub(repository);
    final bloc = buildBloc();
    final states = <ProductListState>[];
    final subscription = bloc.stream.listen(states.add);
    addTearDown(() async {
      await subscription.cancel();
      await bloc.close();
    });

    bloc.add(const ProductListRequested());
    await _flush();
    bloc.add(const ProductListRequested(categorySlug: 'phones'));
    await _flush();

    gates.categories[1].complete(Ok([_phones()]));
    await _flush();
    gates.products.single.complete(Ok([_listing()]));
    await _flush();

    gates.categories.first.complete(Ok([_phones()]));
    await _flush();

    expect(
      states.whereType<ProductListLoaded>().map((state) => state.categorySlug),
      ['phones'],
    );
    expect(gates.products, hasLength(1));
  });

  test('a slower product query does not replace a newer destination', () async {
    final gates = _Gates();
    gates.stub(repository);
    final bloc = buildBloc();
    final states = <ProductListState>[];
    final subscription = bloc.stream.listen(states.add);
    addTearDown(() async {
      await subscription.cancel();
      await bloc.close();
    });

    bloc.add(const ProductListRequested());
    await _flush();
    gates.categories.single.complete(Ok([_phones()]));
    await _flush();
    expect(gates.products, hasLength(1));

    bloc.add(const ProductListRequested(categorySlug: 'phones'));
    await _flush();
    gates.categories[1].complete(Ok([_phones()]));
    await _flush();
    gates.products[1].complete(Ok([_listing()]));
    await _flush();

    final loaded = ProductListLoaded(
      categories: [_phones()],
      products: [_listing()],
      categorySlug: 'phones',
      generation: 2,
    );
    expect(bloc.state, loaded);
    final count = states.length;

    gates.products.first.complete(Ok([_listing()]));
    await _flush();

    expect(states, hasLength(count));
    expect(bloc.state, loaded);
  });

  test('a newer destination replaces an in-flight retry', () async {
    when(repository.getCategories)
        .thenAnswer((_) async => const Err(NetworkFailure()));
    final bloc = buildBloc();
    addTearDown(bloc.close);
    bloc.add(const ProductListRequested(categorySlug: 'phones'));
    await _flush();
    expect(
      bloc.state,
      const ProductListFailure(
        NetworkFailure(),
        categorySlug: 'phones',
        generation: 1,
      ),
    );

    final gates = _Gates();
    gates.stub(repository);
    bloc.add(const ProductListRetried());
    await _flush();
    bloc.add(const ProductListRequested());
    await _flush();

    gates.categories[1].complete(Ok([_phones()]));
    await _flush();
    gates.products.single.complete(Ok([_listing()]));
    await _flush();
    gates.categories.first.complete(Ok([_phones()]));
    await _flush();

    expect(
      bloc.state,
      ProductListLoaded(
        categories: [_phones()],
        products: [_listing()],
        categorySlug: null,
        generation: 3,
      ),
    );
    expect(gates.products, hasLength(1));
  });

  test('a one character query does not wait and sends no name filter', () {
    fakeAsync((async) {
      stubCategories([_phones()]);
      stubProducts([_listing()]);
      final bloc = buildBloc();

      bloc.add(const ProductListSearchChanged(' a '));
      async.flushMicrotasks();
      expect(bloc.state, isA<ProductListLoaded>());
      expect((bloc.state as ProductListLoaded).searchQuery, 'a');
      final query =
          verify(() => repository.getProducts(captureAny())).captured.single
              as ProductListQuery;
      expect(query.searchText, 'a');
      expect(query.namePattern, isNull);
      _finish(bloc, async);
    });
  });

  test('two characters wait, and a third character replaces that wait', () {
    fakeAsync((async) {
      stubCategories([_phones()]);
      stubProducts([_listing()]);
      final bloc = buildBloc();

      bloc.add(const ProductListSearchChanged('ga'));
      async.elapse(const Duration(milliseconds: 349));
      verifyNever(() => repository.getProducts(any()));

      bloc.add(const ProductListSearchChanged('gal'));
      async.elapse(const Duration(milliseconds: 349));
      verifyNever(() => repository.getProducts(any()));

      async.elapse(const Duration(milliseconds: 1));
      _settle(async);

      final query =
          verify(() => repository.getProducts(captureAny())).captured.single
              as ProductListQuery;
      expect(query.searchText, 'gal');
      expect(query.namePattern, '%gal%');
      _finish(bloc, async);
    });
  });

  test('a filter during the search wait is the only product request', () {
    fakeAsync((async) {
      stubCategories([_phones()]);
      stubProducts([_listing()]);
      final bloc = buildBloc();

      bloc.add(const ProductListSearchChanged('ga'));
      async.elapse(const Duration(milliseconds: 100));
      bloc.add(ProductListFiltersChanged(CatalogFilters(inStockOnly: true)));
      _settle(async);
      async.elapse(catalogSearchDebounce);
      _settle(async);

      final queries = verify(() => repository.getProducts(captureAny()))
          .captured
          .cast<ProductListQuery>();
      expect(queries, hasLength(1));
      expect(queries.single.searchText, 'ga');
      expect(queries.single.namePattern, '%ga%');
      expect(queries.single.offset, 0);
      expect(queries.single.filters.inStockOnly, isTrue);
      final state = bloc.state as ProductListLoaded;
      expect(state.searchQuery, 'ga');
      expect(state.filters.inStockOnly, isTrue);
      _finish(bloc, async);
    });
  });

  test(
    'an accepted sort during the search wait is the only product request',
    () {
      fakeAsync((async) {
        stubCategories([_phones()]);
        stubProducts([_listing()]);
        final bloc = buildBloc();

        bloc.add(const ProductListSearchChanged('ga'));
        async.elapse(const Duration(milliseconds: 100));
        bloc.add(const ProductListSortChanged(ProductListSort.priceAscending));
        _settle(async);
        async.elapse(catalogSearchDebounce);
        _settle(async);

        final queries = verify(() => repository.getProducts(captureAny()))
            .captured
            .cast<ProductListQuery>();
        expect(queries, hasLength(1));
        expect(queries.single.searchText, 'ga');
        expect(queries.single.namePattern, '%ga%');
        expect(queries.single.offset, 0);
        expect(queries.single.sort, ProductListSort.priceAscending);
        final state = bloc.state as ProductListLoaded;
        expect(state.searchQuery, 'ga');
        expect(state.sort, ProductListSort.priceAscending);
        _finish(bloc, async);
      });
    },
  );

  test('clear filters during the search wait keeps the pending query', () {
    fakeAsync((async) {
      stubCategories([_phones()]);
      stubProducts([_listing()]);
      final bloc = buildBloc();

      bloc.add(const ProductListSortChanged(ProductListSort.priceDescending));
      _settle(async);
      bloc.add(ProductListFiltersChanged(CatalogFilters(inStockOnly: true)));
      _settle(async);
      clearInteractions(repository);

      bloc.add(const ProductListSearchChanged('ga'));
      async.elapse(const Duration(milliseconds: 100));
      bloc.add(const ProductListFiltersCleared());
      _settle(async);
      async.elapse(catalogSearchDebounce);
      _settle(async);

      final queries = verify(() => repository.getProducts(captureAny()))
          .captured
          .cast<ProductListQuery>();
      expect(queries, hasLength(1));
      expect(queries.single.searchText, 'ga');
      expect(queries.single.namePattern, '%ga%');
      expect(queries.single.offset, 0);
      expect(queries.single.filters, CatalogFilters.empty);
      expect(queries.single.sort, ProductListSort.priceDescending);
      final state = bloc.state as ProductListLoaded;
      expect(state.searchQuery, 'ga');
      expect(state.filters, CatalogFilters.empty);
      expect(state.sort, ProductListSort.priceDescending);
      _finish(bloc, async);
    });
  });

  test('a home request during the search wait clears the query', () {
    fakeAsync((async) {
      stubCategories([_phones()]);
      stubProducts([_listing()]);
      final bloc = buildBloc();

      bloc.add(const ProductListSearchChanged('tv'));
      async.elapse(catalogSearchDebounce);
      _settle(async);
      expect((bloc.state as ProductListLoaded).searchQuery, 'tv');
      clearInteractions(repository);

      bloc.add(const ProductListSearchChanged('ga'));
      async.elapse(const Duration(milliseconds: 100));
      bloc.add(const ProductListRequested());
      _settle(async);
      async.elapse(catalogSearchDebounce);
      _settle(async);

      final queries = verify(() => repository.getProducts(captureAny()))
          .captured
          .cast<ProductListQuery>();
      expect(queries, hasLength(1));
      expect(queries.single.namePattern, isNull);
      expect(queries.single.searchText, isEmpty);
      expect((bloc.state as ProductListLoaded).searchQuery, isEmpty);
      _finish(bloc, async);
    });
  });

  test('clear filters keeps the query and the sort and the route slug', () {
    fakeAsync((async) {
      stubCategories([_phones()]);
      stubProducts([_listing()]);
      final bloc = buildBloc();
      const tabletsId = 'a1000000-0000-4000-8000-000000000002';

      bloc.add(const ProductListRequested(categorySlug: 'phones'));
      _settle(async);
      bloc.add(const ProductListSearchChanged('tv'));
      async.elapse(catalogSearchDebounce);
      _settle(async);
      bloc.add(const ProductListSortChanged(ProductListSort.priceDescending));
      _settle(async);
      bloc.add(
        ProductListFiltersChanged(
          CatalogFilters(
            categoryId: tabletsId,
            minPricePiasters: 1000,
            maxPricePiasters: 5000,
            inStockOnly: true,
            minRating: 4,
          ),
        ),
      );
      _settle(async);
      clearInteractions(repository);

      bloc.add(const ProductListFiltersCleared());
      _settle(async);

      final state = bloc.state as ProductListLoaded;
      expect(state.searchQuery, 'tv');
      expect(state.sort, ProductListSort.priceDescending);
      expect(state.filters, CatalogFilters.empty);
      expect(state.categorySlug, 'phones');
      final query =
          verify(() => repository.getProducts(captureAny())).captured.single
              as ProductListQuery;
      expect(query.categoryId, _phonesId);
      expect(query.searchText, 'tv');
      expect(query.namePattern, '%tv%');
      expect(query.filters, CatalogFilters.empty);
      expect(query.sort, ProductListSort.priceDescending);
      expect(query.offset, 0);
      _finish(bloc, async);
    });
  });

  test('a filter and a sort after the second page reset the offset', () async {
    stubCategories([_phones()]);
    when(() => repository.getProducts(any())).thenAnswer((_) async {
      return Ok(
        List.generate(catalogPageSize + 1, (index) {
          return _listing(index: index + 1);
        }),
      );
    });
    final bloc = buildBloc();
    addTearDown(bloc.close);

    bloc.add(const ProductListRequested(categorySlug: 'phones'));
    await _flush();
    bloc.add(const ProductListLoadMore());
    await _flush();
    final secondPage = bloc.state as ProductListLoaded;
    expect(secondPage.products, hasLength(catalogPageSize * 2));
    clearInteractions(repository);

    bloc.add(ProductListFiltersChanged(CatalogFilters(inStockOnly: true)));
    await _flush();
    bloc.add(const ProductListSortChanged(ProductListSort.priceAscending));
    await _flush();

    final queries = verify(() => repository.getProducts(captureAny())).captured
        .cast<ProductListQuery>();
    expect(queries, hasLength(2));
    expect(queries.every((query) => query.offset == 0), isTrue);
    expect(queries.first.filters.inStockOnly, isTrue);
    expect(queries.last.sort, ProductListSort.priceAscending);
    expect(
      (bloc.state as ProductListLoaded).products,
      hasLength(catalogPageSize),
    );
  });

  test('load more appends and drops the extra row', () async {
    stubCategories([_phones()]);
    when(() => repository.getProducts(any())).thenAnswer((invocation) async {
      final query = invocation.positionalArguments.single as ProductListQuery;
      if (query.offset == 0) {
        return Ok(
          List.generate(catalogPageSize + 1, (index) {
            return _listing(index: index + 1);
          }),
        );
      }
      return Ok([
        _listing(index: catalogPageSize + 1),
        _listing(index: catalogPageSize + 2),
      ]);
    });
    final bloc = buildBloc();
    addTearDown(bloc.close);

    bloc.add(const ProductListRequested());
    await _flush();
    final first = bloc.state as ProductListLoaded;
    expect(first.products, hasLength(catalogPageSize));
    expect(first.hasMore, isTrue);
    expect(first.products.last.id, _listing(index: catalogPageSize).id);

    bloc.add(const ProductListLoadMore());
    await _flush();
    final second = bloc.state as ProductListLoaded;
    expect(second.products, hasLength(catalogPageSize + 2));
    expect(second.hasMore, isFalse);
    expect(second.products.last.id, _listing(index: catalogPageSize + 2).id);
    final query =
        verify(() => repository.getProducts(captureAny())).captured.last
            as ProductListQuery;
    expect(query.offset, catalogPageSize);
    expect(query.limit, catalogPageSize + 1);
  });

  test('a load more that finishes after a filter change is dropped', () async {
    stubCategories([_phones()]);
    when(() => repository.getProducts(any())).thenAnswer((_) async {
      return Ok(
        List.generate(catalogPageSize + 1, (index) {
          return _listing(index: index + 1);
        }),
      );
    });
    final bloc = buildBloc();
    addTearDown(bloc.close);
    bloc.add(const ProductListRequested());
    await _flush();

    final gates = _Gates();
    gates.stub(repository);
    bloc.add(const ProductListLoadMore());
    await _flush();
    bloc.add(ProductListFiltersChanged(CatalogFilters(inStockOnly: true)));
    await _flush();

    gates.categories.single.complete(Ok([_phones()]));
    await _flush();
    gates.products[1].complete(Ok([_listing(index: 2)]));
    await _flush();
    gates.products.first.complete(
      Ok(List.generate(3, (index) => _listing(index: index + 20))),
    );
    await _flush();

    final state = bloc.state as ProductListLoaded;
    expect(state.products, [_listing(index: 2)]);
    expect(state.filters.inStockOnly, isTrue);
  });

  test(
    'an in-flight category response does not replace a newer search',
    () async {
      final gates = _Gates();
      gates.stub(repository);
      final bloc = buildBloc();
      addTearDown(bloc.close);

      bloc.add(const ProductListRequested(categorySlug: 'phones'));
      await _flush();
      bloc.add(const ProductListSearchChanged('a'));
      await _flush();

      gates.categories[1].complete(Ok([_phones()]));
      await _flush();
      gates.products.single.complete(Ok([_listing(index: 2)]));
      await _flush();
      gates.categories.first.complete(Ok([_phones()]));
      await _flush();

      final state = bloc.state as ProductListLoaded;
      expect(state.searchQuery, 'a');
      expect(state.products, [_listing(index: 2)]);
      expect(gates.products, hasLength(1));
    },
  );

  test('an in-flight search does not replace a newer filter', () {
    fakeAsync((async) {
      final gates = _Gates();
      gates.stub(repository);
      final bloc = buildBloc();

      bloc.add(const ProductListRequested());
      _settle(async);
      gates.categories.single.complete(Ok([_phones()]));
      _settle(async);
      gates.products.single.complete(Ok([_listing()]));
      _settle(async);

      bloc.add(const ProductListSearchChanged('ga'));
      async.elapse(catalogSearchDebounce);
      _settle(async);
      gates.categories.last.complete(Ok([_phones()]));
      _settle(async);

      bloc.add(ProductListFiltersChanged(CatalogFilters(inStockOnly: true)));
      _settle(async);
      gates.categories.last.complete(Ok([_phones()]));
      _settle(async);
      gates.products.last.complete(Ok([_listing(index: 2)]));
      _settle(async);
      gates.products[1].complete(Ok([_listing(index: 3)]));
      _settle(async);

      final state = bloc.state as ProductListLoaded;
      expect(state.products, [_listing(index: 2)]);
      expect(state.filters.inStockOnly, isTrue);
      expect(state.searchQuery, 'ga');
      _finish(bloc, async);
    });
  });

  test('home ignores a sort change', () {
    fakeAsync((async) {
      stubCategories([_phones()]);
      stubProducts([_listing()]);
      final bloc = HomeProductListBloc(
        getCategories: GetCategories(repository),
        getProducts: GetProducts(repository),
      );

      bloc.add(const ProductListRequested());
      _settle(async);
      clearInteractions(repository);
      bloc.add(const ProductListSortChanged(ProductListSort.priceAscending));
      _settle(async);

      verifyNever(() => repository.getProducts(any()));
      expect((bloc.state as ProductListLoaded).sort, ProductListSort.newest);
      _finish(bloc, async);
    });
  });

  test(
    'a 4+ filter reloads from offset 0 and keeps the query and the sort',
    () {
      fakeAsync((async) {
        stubCategories([_phones()]);
        stubProducts([_listing()]);
        final bloc = buildBloc();

        bloc.add(const ProductListRequested());
        _settle(async);
        bloc.add(const ProductListSearchChanged('tv'));
        async.elapse(catalogSearchDebounce);
        _settle(async);
        bloc.add(const ProductListSortChanged(ProductListSort.priceDescending));
        _settle(async);
        clearInteractions(repository);

        bloc.add(ProductListFiltersChanged(CatalogFilters(minRating: 4)));
        _settle(async);

        final state = bloc.state as ProductListLoaded;
        expect(state.searchQuery, 'tv');
        expect(state.sort, ProductListSort.priceDescending);
        expect(state.filters, CatalogFilters(minRating: 4));
        final query =
            verify(() => repository.getProducts(captureAny())).captured.single
                as ProductListQuery;
        expect(query.offset, 0);
        expect(query.searchText, 'tv');
        expect(query.namePattern, '%tv%');
        expect(query.sort, ProductListSort.priceDescending);
        expect(query.filters, CatalogFilters(minRating: 4));
        expect(query.filters.minRating, 4);
        _finish(bloc, async);
      });
    },
  );

  test('a 3+ filter is stored and forwarded', () {
    fakeAsync((async) {
      stubCategories([_phones()]);
      stubProducts([_listing()]);
      final bloc = buildBloc();

      bloc.add(const ProductListRequested());
      _settle(async);
      clearInteractions(repository);

      bloc.add(ProductListFiltersChanged(CatalogFilters(minRating: 3)));
      _settle(async);

      final state = bloc.state as ProductListLoaded;
      expect(state.filters, CatalogFilters(minRating: 3));
      expect(state.filters.minRating, 3);
      final query =
          verify(() => repository.getProducts(captureAny())).captured.single
              as ProductListQuery;
      expect(query.offset, 0);
      expect(query.filters.minRating, 3);
      _finish(bloc, async);
    });
  });

  test('rating sort keeps the applied filters and reloads from offset 0', () {
    fakeAsync((async) {
      stubCategories([_phones()]);
      stubProducts([_listing()]);
      final bloc = buildBloc();

      bloc.add(const ProductListRequested());
      _settle(async);
      bloc.add(ProductListFiltersChanged(CatalogFilters(minRating: 4)));
      _settle(async);
      clearInteractions(repository);

      bloc.add(const ProductListSortChanged(ProductListSort.rating));
      _settle(async);

      final state = bloc.state as ProductListLoaded;
      expect(state.sort, ProductListSort.rating);
      expect(state.filters, CatalogFilters(minRating: 4));
      final query =
          verify(() => repository.getProducts(captureAny())).captured.single
              as ProductListQuery;
      expect(query.offset, 0);
      expect(query.sort, ProductListSort.rating);
      expect(query.filters, CatalogFilters(minRating: 4));
      _finish(bloc, async);
    });
  });

  test('home ignores a rating sort change', () {
    fakeAsync((async) {
      stubCategories([_phones()]);
      stubProducts([_listing()]);
      final bloc = HomeProductListBloc(
        getCategories: GetCategories(repository),
        getProducts: GetProducts(repository),
      );

      bloc.add(const ProductListRequested());
      _settle(async);
      clearInteractions(repository);
      bloc.add(const ProductListSortChanged(ProductListSort.rating));
      _settle(async);

      verifyNever(() => repository.getProducts(any()));
      expect((bloc.state as ProductListLoaded).sort, ProductListSort.newest);
      _finish(bloc, async);
    });
  });

  test('a category request on the home bloc accepts rating sort', () {
    fakeAsync((async) {
      stubCategories([_phones()]);
      stubProducts([_listing()]);
      final bloc = HomeProductListBloc(
        getCategories: GetCategories(repository),
        getProducts: GetProducts(repository),
      );

      bloc.add(const ProductListRequested(categorySlug: 'phones'));
      _settle(async);
      clearInteractions(repository);

      bloc.add(const ProductListSortChanged(ProductListSort.rating));
      _settle(async);

      final state = bloc.state as ProductListLoaded;
      expect(state.categorySlug, 'phones');
      expect(state.sort, ProductListSort.rating);
      final query =
          verify(() => repository.getProducts(captureAny())).captured.single
              as ProductListQuery;
      expect(query.categoryId, _phonesId);
      expect(query.offset, 0);
      expect(query.sort, ProductListSort.rating);
      _finish(bloc, async);
    });
  });

  test('a home request after a category rating filter clears that filter', () {
    fakeAsync((async) {
      stubCategories([_phones()]);
      stubProducts([_listing()]);
      final bloc = HomeProductListBloc(
        getCategories: GetCategories(repository),
        getProducts: GetProducts(repository),
      );

      bloc.add(const ProductListRequested(categorySlug: 'phones'));
      _settle(async);
      bloc.add(ProductListFiltersChanged(CatalogFilters(minRating: 4)));
      _settle(async);
      bloc.add(const ProductListSortChanged(ProductListSort.rating));
      _settle(async);
      clearInteractions(repository);

      bloc.add(const ProductListRequested());
      _settle(async);

      final state = bloc.state as ProductListLoaded;
      expect(state.categorySlug, isNull);
      expect(state.filters, CatalogFilters.empty);
      expect(state.sort, ProductListSort.newest);
      final query =
          verify(() => repository.getProducts(captureAny())).captured.single
              as ProductListQuery;
      expect(query.categoryId, isNull);
      expect(query.filters, CatalogFilters.empty);
      expect(query.filters.minRating, isNull);
      expect(query.sort, ProductListSort.newest);
      expect(query.offset, 0);
      _finish(bloc, async);
    });
  });

  test('a 4+ filter during the search wait is the only product request', () {
    fakeAsync((async) {
      stubCategories([_phones()]);
      stubProducts([_listing()]);
      final bloc = buildBloc();

      bloc.add(const ProductListSearchChanged('ga'));
      async.elapse(const Duration(milliseconds: 100));
      bloc.add(ProductListFiltersChanged(CatalogFilters(minRating: 4)));
      _settle(async);
      async.elapse(catalogSearchDebounce);
      _settle(async);

      final queries = verify(() => repository.getProducts(captureAny()))
          .captured
          .cast<ProductListQuery>();
      expect(queries, hasLength(1));
      expect(queries.single.searchText, 'ga');
      expect(queries.single.namePattern, '%ga%');
      expect(queries.single.offset, 0);
      expect(queries.single.filters.minRating, 4);
      final state = bloc.state as ProductListLoaded;
      expect(state.searchQuery, 'ga');
      expect(state.filters.minRating, 4);
      _finish(bloc, async);
    });
  });

  test('load more after a 4+ filter keeps the rating and the sort', () async {
    stubCategories([_phones()]);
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
    addTearDown(bloc.close);

    bloc.add(const ProductListRequested());
    await _flush();
    bloc.add(ProductListFiltersChanged(CatalogFilters(minRating: 4)));
    await _flush();
    bloc.add(const ProductListSortChanged(ProductListSort.rating));
    await _flush();
    expect((bloc.state as ProductListLoaded).hasMore, isTrue);
    clearInteractions(repository);

    bloc.add(const ProductListLoadMore());
    await _flush();

    final query =
        verify(() => repository.getProducts(captureAny())).captured.single
            as ProductListQuery;
    expect(query.offset, catalogPageSize);
    expect(query.filters.minRating, 4);
    expect(query.sort, ProductListSort.rating);
    final state = bloc.state as ProductListLoaded;
    expect(state.filters.minRating, 4);
    expect(state.sort, ProductListSort.rating);
  });

  test(
    'a load more that finishes after a 4+ filter change is dropped',
    () async {
      stubCategories([_phones()]);
      when(() => repository.getProducts(any())).thenAnswer((_) async {
        return Ok(
          List.generate(catalogPageSize + 1, (index) {
            return _listing(index: index + 1);
          }),
        );
      });
      final bloc = buildBloc();
      addTearDown(bloc.close);
      bloc.add(const ProductListRequested());
      await _flush();

      final gates = _Gates();
      gates.stub(repository);
      bloc.add(const ProductListLoadMore());
      await _flush();
      bloc.add(ProductListFiltersChanged(CatalogFilters(minRating: 4)));
      await _flush();

      gates.categories.single.complete(Ok([_phones()]));
      await _flush();
      gates.products[1].complete(Ok([_listing(index: 2)]));
      await _flush();
      gates.products.first.complete(
        Ok(List.generate(3, (index) => _listing(index: index + 20))),
      );
      await _flush();

      final state = bloc.state as ProductListLoaded;
      expect(state.products, [_listing(index: 2)]);
      expect(state.filters, CatalogFilters(minRating: 4));
      expect(state.filters.minRating, 4);
    },
  );
}

Future<void> _flush() async {
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
}

/// Completers in call order, so a test can finish the newer request first.
final class _Gates {
  final List<Completer<Result<List<Category>>>> categories = [];
  final List<Completer<Result<List<ProductListing>>>> products = [];

  void stub(_MockCatalogRepository repository) {
    when(repository.getCategories).thenAnswer((_) {
      final gate = Completer<Result<List<Category>>>();
      categories.add(gate);
      return gate.future;
    });
    when(() => repository.getProducts(any())).thenAnswer((_) {
      final gate = Completer<Result<List<ProductListing>>>();
      products.add(gate);
      return gate.future;
    });
  }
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

void _settle(FakeAsync async) {
  async.flushMicrotasks();
  async.elapse(const Duration(milliseconds: 1));
  async.flushMicrotasks();
}

void _finish(ProductListBloc bloc, FakeAsync async) {
  unawaited(bloc.close());
  async.flushMicrotasks();
}
