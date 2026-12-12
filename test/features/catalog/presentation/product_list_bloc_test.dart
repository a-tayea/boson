import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:boson/core/error/failure.dart';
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
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockCatalogRepository extends Mock implements CatalogRepository {}

const _phonesId = 'a1000000-0000-4000-8000-000000000001';
const _productId = 'a2000000-0000-4000-8000-000000000001';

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
    'a home request loads every product with no limit',
    build: buildBloc,
    setUp: () {
      stubCategories([_phones()]);
      stubProducts([_listing()]);
    },
    act: (bloc) => bloc.add(const ProductListRequested()),
    expect: () => [
      const ProductListLoading(),
      ProductListLoaded(
        categories: [_phones()],
        products: [_listing()],
        categorySlug: null,
      ),
    ],
    verify: (_) {
      final query =
          verify(() => repository.getProducts(captureAny())).captured.single
              as ProductListQuery;
      expect(query, ProductListQuery());
      expect(query.limit, isNull);
      expect(query.categoryId, isNull);
      expect(query.offset, 0);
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
      const ProductListLoading(),
      ProductListLoaded(
        categories: [_phones()],
        products: [_listing()],
        categorySlug: 'phones',
      ),
    ],
    verify: (_) {
      final query =
          verify(() => repository.getProducts(captureAny())).captured.single
              as ProductListQuery;
      expect(query, ProductListQuery(categoryId: _phonesId));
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
      const ProductListLoading(),
      ProductListEmpty(categories: [_phones()], categorySlug: 'phones'),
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
      const ProductListLoading(),
      const ProductListFailure(NetworkFailure(), categorySlug: null),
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
      const ProductListLoading(),
      const ProductListFailure(ServerFailure(), categorySlug: 'phones'),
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
      const ProductListLoading(),
      ProductListEmpty(categories: [_phones()], categorySlug: 'missing'),
    ],
    verify: (_) {
      verifyNever(() => repository.getProducts(any()));
    },
  );

  blocTest<ProductListBloc, ProductListState>(
    'retry from a failure repeats that slug',
    build: buildBloc,
    seed: () =>
        const ProductListFailure(NetworkFailure(), categorySlug: 'phones'),
    setUp: () {
      stubCategories([_phones()]);
      stubProducts([_listing()]);
    },
    act: (bloc) => bloc.add(const ProductListRetried()),
    expect: () => [
      const ProductListLoading(),
      ProductListLoaded(
        categories: [_phones()],
        products: [_listing()],
        categorySlug: 'phones',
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
      const ProductListFailure(NetworkFailure(), categorySlug: 'phones'),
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
      ),
    );
    expect(gates.products, hasLength(1));
  });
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

ProductListing _listing() {
  return ProductListing(
    id: _productId,
    categoryId: _phonesId,
    name: 'Galaxy S24 Ultra 5G',
    description: 'Titanium flagship.',
    createdAt: DateTime.utc(2026, 6, 17, 17),
    rating: const ProductRating(average: 4.8, count: 128),
    minPricePiasters: 4899000,
    inStock: true,
    thumbnailPath: 'phones/galaxy-s24-ultra-5g/titanium-gray/1.png',
  );
}
